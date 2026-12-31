import Foundation
import CryptoKit
import CNIOBoringSSL

/// Сопряжение по 6-значному коду (WADB / Wireless debugging pairing):
/// TCP → TLS 1.3 с нашим сертификатом → TLS exporter "adb-label\0" →
/// SPAKE2 → HKDF → AES-128-GCM обмен 8192-байтовыми PeerInfo.
enum WadbPairing {
    static let hostKeyType: UInt8 = 0
    static let deviceGuidType: UInt8 = 1
    static let peerInfoSize = 8192
    static let gcmTagSize = 16

    static func validate(code: String) throws -> String {
        let c = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard c.count == 6, c.allSatisfy({ $0 >= "0" && $0 <= "9" }) else {
            throw AdbError.auth("Введите 6 цифр кода сопряжения с экрана шлема.")
        }
        return c
    }

    /// Сопряжение с портом _adb-tls-pairing._tcp. Возвращает GUID шлема.
    static func pair(host: String, port: UInt16, code rawCode: String,
                     timeout: TimeInterval = 25, log: (String) -> Void = { _ in }) throws -> String {
        let code = try validate(code: rawCode)
        let sock = try AdbSocket(host: host, port: port, connectTimeout: 8)
        sock.setTimeout(timeout)
        let tls: TlsChannel
        do {
            let identity = try TlsIdentity.load()
            tls = try TlsChannel(fd: sock.takeFD(), identity: identity, name: "Pairing TLS")
        } catch {
            sock.close()
            throw error
        }
        defer { tls.close() }

        log("TLS 1.3 с шлемом установлен.")
        let exported = try tls.exportKeyingMaterial(label: Data("adb-label\0".utf8), length: 64)
        var password = Data(code.utf8)
        password.append(exported)

        // SPAKE2 (client = alice), имена как в AOSP: с завершающим NUL
        let clientName = Array("adb pair client\0".utf8)
        let serverName = Array("adb pair server\0".utf8)
        let spake: OpaquePointer? = clientName.withUnsafeBufferPointer { cp in
            serverName.withUnsafeBufferPointer { sp in
                SPAKE2_CTX_new(spake2_role_alice, cp.baseAddress, cp.count, sp.baseAddress, sp.count)
            }
        }
        guard let ctx = spake else { throw AdbError.auth("Не удалось создать SPAKE2-контекст") }
        defer { SPAKE2_CTX_free(ctx) }

        var msg = [UInt8](repeating: 0, count: 64)
        var msgLen = 0
        let genOK: Int32 = password.withUnsafeBytes { (pw: UnsafeRawBufferPointer) in
            SPAKE2_generate_msg(ctx, &msg, &msgLen, 32, pw.bindMemory(to: UInt8.self).baseAddress, pw.count)
        }
        guard genOK == 1, msgLen == 32 else { throw AdbError.auth("SPAKE2_generate_msg failed") }
        try writePacket(tls, type: 0, payload: Data(msg[0..<msgLen]))

        let theirMsg = try readPacket(tls, expectedType: 0, expectedSize: 32)
        var keyMat = [UInt8](repeating: 0, count: 64)
        var keyLen = 0
        let procOK: Int32 = theirMsg.withUnsafeBytes { tp in
            SPAKE2_process_msg(ctx, &keyMat, &keyLen, 64, tp.bindMemory(to: UInt8.self).baseAddress, theirMsg.count)
        }
        guard procOK == 1, keyLen > 0 else { throw AdbError.auth("SPAKE2_process_msg failed") }
        let keyMaterial = Data(keyMat.prefix(keyLen))
        let aesKey = deriveKey(keyMaterial)
        log("SPAKE2: общий ключ получен (\(keyLen) байт), AES-128-GCM готов.")

        // clientInfo: [0]=0 (host key) + ADB public key payload
        let pubPayload = try AdbIdentity.publicKeyPayload()
        guard pubPayload.count < peerInfoSize else { throw AdbError.auth("Слишком длинный публичный ключ") }
        var clientInfo = Data(count: peerInfoSize)
        clientInfo[0] = hostKeyType
        clientInfo.replaceSubrange(1..<(1 + pubPayload.count), with: pubPayload)

        let encClient = try aesSeal(clientInfo, key: aesKey)
        guard encClient.count == peerInfoSize + gcmTagSize else { throw AdbError.auth("Некорректный размер зашифрованного clientInfo") }
        try writePacket(tls, type: 1, payload: encClient)

        let encPeer = try readPacket(tls, expectedType: 1, expectedSize: peerInfoSize + gcmTagSize)
        let peer = try aesOpen(encPeer, key: aesKey)
        guard peer.count >= 2, peer[0] == deviceGuidType else {
            throw AdbError.auth("Шлем вернул некорректные данные сопряжения")
        }
        let bytes = [UInt8](peer)
        var end = 1
        while end < bytes.count && bytes[end] != 0 { end += 1 }
        guard end > 1 else { throw AdbError.auth("Шлем не вернул GUID") }
        guard let guid = String(bytes: bytes[1..<end], encoding: .ascii) else {
            throw AdbError.auth("Некорректный GUID шлема")
        }
        log("Сопряжение завершено, GUID шлема: \(guid)")
        return guid
    }

    // MARK: - пакеты

    static func writePacket(_ tls: TlsChannel, type: UInt8, payload: Data) throws {
        var p = Data([1, type])
        let len = UInt32(payload.count)
        p.append(UInt8((len >> 24) & 0xFF))
        p.append(UInt8((len >> 16) & 0xFF))
        p.append(UInt8((len >> 8) & 0xFF))
        p.append(UInt8(len & 0xFF))
        p.append(payload)
        try tls.writeAll(p)
    }

    static func readPacket(_ tls: TlsChannel, expectedType: UInt8, expectedSize: Int) throws -> Data {
        let h = try tls.readExact(6)
        let b = [UInt8](h)
        guard b[0] == 1 else { throw AdbError.auth("Неожиданная версия пакета сопряжения") }
        let len = (Int(b[2]) << 24) | (Int(b[3]) << 16) | (Int(b[4]) << 8) | Int(b[5])
        guard b[1] == expectedType, len == expectedSize else {
            throw AdbError.auth("Неожиданный пакет сопряжения (тип \(b[1]), длина \(len))")
        }
        return try tls.readExact(len)
    }

    // MARK: - крипто

    /// HKDF-SHA256 (Extract с нулевым salt → Expand с info "adb pairing_auth aes-128-gcm key", 16 байт).
    static func deriveKey(_ keyMaterial: Data) -> Data {
        let zero = SymmetricKey(data: Data(count: 32))
        let prk = HMAC<SHA256>.authenticationCode(for: keyMaterial, using: zero)
        var info = Data("adb pairing_auth aes-128-gcm key".utf8)
        info.append(0x01)
        let okm = HMAC<SHA256>.authenticationCode(for: info, using: SymmetricKey(data: Data(prk)))
        return Data(okm.prefix(16))
    }

    static func aesSeal(_ plaintext: Data, key: Data) throws -> Data {
        let nonce = try AES.GCM.Nonce(data: Data(count: 12))
        let sealed = try AES.GCM.seal(plaintext, using: SymmetricKey(data: key), nonce: nonce)
        var out = Data(sealed.ciphertext)
        out.append(Data(sealed.tag))
        return out
    }

    static func aesOpen(_ box: Data, key: Data) throws -> Data {
        guard box.count > gcmTagSize else { throw AdbError.auth("Слишком короткий зашифрованный пакет") }
        let ct = Data(box.prefix(box.count - gcmTagSize))
        let tag = Data(box.suffix(gcmTagSize))
        let nonce = try AES.GCM.Nonce(data: Data(count: 12))
        let sb = try AES.GCM.SealedBox(nonce: nonce, ciphertext: ct, tag: tag)
        do {
            return try AES.GCM.open(sb, using: SymmetricKey(data: key))
        } catch {
            throw AdbError.auth("Не удалось расшифровать данные сопряжения (неверный код?)")
        }
    }
}
