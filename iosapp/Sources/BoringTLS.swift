import Foundation
import Security
import CNIOBoringSSL

/// TLS 1.3 клиент/сервер поверх BoringSSL с самоподписанным сертификатом
/// из нашего RSA-ключа ADB-идентичности (как Android Keystore в WADB).
final class TlsIdentity {
    private static let lock = NSLock()
    private static var shared: TlsIdentity?

    static func load() throws -> TlsIdentity {
        lock.lock()
        defer { lock.unlock() }
        if let s = shared { return s }
        let s = try TlsIdentity()
        shared = s
        return s
    }

    let x509: OpaquePointer
    let pkey: OpaquePointer

    private init(x509: OpaquePointer, pkey: OpaquePointer) {
        self.x509 = x509
        self.pkey = pkey
    }

    convenience init() throws {
        let secKey = try AdbIdentity.privateKey()
        var err: Unmanaged<CFError>?
        guard let pkcs1 = SecKeyCopyExternalRepresentation(secKey, &err) as Data? else {
            throw AdbError.auth("Не удалось экспортировать RSA-ключ для TLS: \(err?.takeRetainedValue().localizedDescription ?? "ошибка")")
        }

        // PKCS#1 RSAPrivateKey -> EVP_PKEY
        var cbs = CBS()
        var rsa: OpaquePointer?
        pkcs1.withUnsafeBytes { raw in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return }
            CBS_init(&cbs, base, raw.count)
            rsa = RSA_parse_private_key(&cbs)
        }
        guard let rsaKey = rsa else {
            throw AdbError.auth("BoringSSL не смог разобрать RSA-ключ")
        }
        guard let pk = EVP_PKEY_new() else {
            RSA_free(rsaKey)
            throw AdbError.auth("EVP_PKEY_new failed")
        }
        let rc = EVP_PKEY_set1_RSA(pk, rsaKey)
        RSA_free(rsaKey)
        guard rc == 1 else {
            EVP_PKEY_free(pk)
            throw AdbError.auth("EVP_PKEY_set1_RSA failed")
        }

        // Самоподписанный X.509 сертификат с нашим публичным ключом
        guard let x = X509_new() else {
            EVP_PKEY_free(pk)
            throw AdbError.auth("X509_new failed")
        }
        var ok = true
        ok = ok && X509_set_version(x, 2) == 1
        if let serial = X509_get_serialNumber(x) {
            ok = ok && ASN1_INTEGER_set(serial, 1) == 1
        } else {
            ok = false
        }
        ok = ok && X509_gmtime_adj(X509_getm_notBefore(x), 0) != nil
        ok = ok && X509_gmtime_adj(X509_getm_notAfter(x), 10 * 365 * 24 * 3600) != nil
        guard ok, let name = X509_NAME_new() else {
            X509_free(x); EVP_PKEY_free(pk)
            throw AdbError.auth("Не удалось собрать сертификат")
        }
        let cnBytes = Array("PryanikQuestROOT".utf8)
        var nameOk = false
        cnBytes.withUnsafeBufferPointer { buf in
            nameOk = X509_NAME_add_entry_by_txt(name, "CN", 0x1000 /* MBSTRING_UTF8 */,
                                                buf.baseAddress, Int(buf.count), -1, 0) == 1
        }
        if nameOk {
            nameOk = X509_set_issuer_name(x, name) == 1 && X509_set_subject_name(x, name) == 1
        }
        X509_NAME_free(name)
        guard nameOk, X509_set_pubkey(x, pk) == 1, X509_sign(x, pk, EVP_sha256()) > 0 else {
            X509_free(x); EVP_PKEY_free(pk)
            throw AdbError.auth("Не удалось подписать сертификат")
        }
        self.init(x509: x, pkey: pk)
    }

    /// SSL_CTX для TLS 1.3 (client или server). Клиент не проверяет серверный
    /// сертификат (как PairingPeerTrust/LocalAdbCertificate в WADB); сервер
    /// принимает любой клиентский сертификат.
    func makeContext(server: Bool = false) throws -> OpaquePointer {
        let method = server ? TLS_server_method() : TLS_client_method()
        guard let ctx = SSL_CTX_new(method) else {
            throw AdbError.auth("SSL_CTX_new failed")
        }
        var ok = SSL_CTX_set_min_proto_version(ctx, UInt16(0x0304)) == 1
        ok = ok && SSL_CTX_set_max_proto_version(ctx, UInt16(0x0304)) == 1
        if server {
            let cb: @convention(c) (OpaquePointer?, UnsafeMutablePointer<UInt8>?) -> ssl_verify_result_t = { _, _ in
                ssl_verify_ok
            }
            SSL_CTX_set_custom_verify(ctx, Int32(SSL_VERIFY_PEER), cb)
        }
        ok = ok && SSL_CTX_use_certificate(ctx, x509) == 1
        ok = ok && SSL_CTX_use_PrivateKey(ctx, pkey) == 1
        guard ok else {
            SSL_CTX_free(ctx)
            throw AdbError.auth("Не удалось настроить TLS-контекст")
        }
        return ctx
    }
}

/// TLS 1.3 канал поверх уже подключённого TCP-сокета (владеет fd).
final class TlsChannel: AdbByteStream {
    private var ssl: OpaquePointer?
    private var ctx: OpaquePointer?
    private var fd: Int32
    private let name: String

    init(fd: Int32, identity: TlsIdentity, server: Bool = false, name: String = "TLS") throws {
        self.fd = fd
        self.name = name
        let c: OpaquePointer
        do {
            c = try identity.makeContext(server: server)
        } catch {
            if fd >= 0 { Darwin.close(fd) }
            self.fd = -1
            throw error
        }
        ctx = c
        guard let s = SSL_new(c) else {
            SSL_CTX_free(c)
            ctx = nil
            if fd >= 0 { Darwin.close(fd) }
            self.fd = -1
            throw AdbError.connection("Не удалось создать TLS-сессию")
        }
        ssl = s
        guard SSL_set_fd(s, fd) == 1 else {
            cleanup()
            throw AdbError.connection("SSL_set_fd failed")
        }
        if server { SSL_set_accept_state(s) } else { SSL_set_connect_state(s) }
        do {
            try handshake(server: server)
        } catch {
            cleanup()
            throw error
        }
    }

    private func handshake(server: Bool) throws {
        guard let s = ssl else { throw AdbError.connection("TLS не инициализирован") }
        let deadline = Date().addingTimeInterval(20)
        while true {
            let r = server ? SSL_accept(s) : SSL_connect(s)
            if r == 1 { return }
            let e = SSL_get_error(s, r)
            if e == SSL_ERROR_WANT_READ || e == SSL_ERROR_WANT_WRITE {
                if Date() > deadline { throw AdbError.timeout("Таймаут TLS-рукопожатия") }
                continue
            }
            if errno == EAGAIN || errno == EWOULDBLOCK {
                throw AdbError.timeout("Таймаут TLS-рукопожатия")
            }
            throw AdbError.connection("\(name): TLS-рукопожатие не удалось (SSL error \(e))")
        }
    }

    func exportKeyingMaterial(label: Data, length: Int) throws -> Data {
        guard let s = ssl else { throw AdbError.connection("TLS не подключён") }
        var out = Data(count: length)
        let rc: Int32 = out.withUnsafeMutableBytes { buf in
            label.withUnsafeBytes { lp in
                SSL_export_keying_material(
                    s,
                    buf.bindMemory(to: UInt8.self).baseAddress,
                    length,
                    lp.bindMemory(to: CChar.self).baseAddress,
                    label.count,
                    nil, 0, 0
                )
            }
        }
        guard rc == 1 else { throw AdbError.auth("Не удалось экспортировать ключевой материал TLS") }
        return out
    }

    func readExact(_ n: Int) throws -> Data {
        if n == 0 { return Data() }
        guard let s = ssl else { throw AdbError.connection("TLS не подключён") }
        var data = Data(count: n)
        var got = 0
        try data.withUnsafeMutableBytes { (raw: UnsafeMutableRawBufferPointer) in
            guard let base = raw.baseAddress else { return }
            while got < n {
                errno = 0
                let r = SSL_read(s, base + got, Int32(n - got))
                if r > 0 { got += Int(r); continue }
                let e = SSL_get_error(s, r)
                let err = errno
                // Блокирующий сокет с SO_RCVTIMEO: по таймауту recv возвращает EAGAIN,
                // а BoringSSL выставляет WANT_READ — нельзя уходить в бесконечный цикл.
                if err == EINTR { continue }
                if err == EAGAIN || err == EWOULDBLOCK { throw AdbError.timeout("Таймаут ADB-операции") }
                if e == SSL_ERROR_ZERO_RETURN {
                    throw AdbError.connection(got == 0 ? "Шлем закрыл соединение" : "Шлем закрыл соединение посреди пакета")
                }
                if e == SSL_ERROR_WANT_READ || e == SSL_ERROR_WANT_WRITE { continue }
                throw AdbError.connection("Ошибка чтения TLS (SSL error \(e)): шлем отклонил ключ или закрыл соединение")
            }
        }
        return data
    }

    func writeAll(_ data: Data) throws {
        if data.isEmpty { return }
        guard let s = ssl else { throw AdbError.connection("TLS не подключён") }
        var sent = 0
        try data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            guard let base = raw.baseAddress else { return }
            while sent < data.count {
                errno = 0
                let r = SSL_write(s, base + sent, Int32(data.count - sent))
                if r > 0 { sent += Int(r); continue }
                let e = SSL_get_error(s, r)
                let err = errno
                if err == EINTR { continue }
                if err == EAGAIN || err == EWOULDBLOCK { throw AdbError.timeout("Таймаут записи в ADB") }
                if e == SSL_ERROR_WANT_READ || e == SSL_ERROR_WANT_WRITE { continue }
                throw AdbError.connection("Ошибка записи TLS (SSL error \(e))")
            }
        }
    }

    func setTimeout(_ t: TimeInterval) {
        guard fd >= 0 else { return }
        let sec = Int(t)
        let usec = Int32((t - Double(sec)) * 1_000_000)
        var tv = timeval(tv_sec: sec, tv_usec: usec)
        let size = socklen_t(MemoryLayout<timeval>.size)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, size)
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, size)
    }

    func close() {
        cleanup()
    }

    private func cleanup() {
        if let s = ssl {
            SSL_shutdown(s)
            SSL_free(s)
            ssl = nil
        }
        if let c = ctx {
            SSL_CTX_free(c)
            ctx = nil
        }
        if fd >= 0 {
            Darwin.close(fd)
            fd = -1
        }
    }

    deinit {
        cleanup()
    }
}
