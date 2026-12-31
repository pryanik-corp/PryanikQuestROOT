import Foundation

/// Общий интерфейс байтового потока: обычный сокет или TLS-канал поверх него.
protocol AdbByteStream: AnyObject {
    func readExact(_ n: Int) throws -> Data
    func writeAll(_ data: Data) throws
    func setTimeout(_ t: TimeInterval)
    func close()
}

enum AdbError: LocalizedError {
    case connection(String)
    case timeout(String)
    case auth(String)
    case wire(String)
    case stream(String)
    case flow(String)

    var errorDescription: String? {
        switch self {
        case .connection(let m), .timeout(let m), .auth(let m), .wire(let m), .stream(let m), .flow(let m):
            return m
        }
    }
}

extension Data {
    mutating func appendLE(_ v: UInt32) {
        var x = v.littleEndian
        Swift.withUnsafeBytes(of: &x) { append(contentsOf: $0) }
    }

    func leU32(_ off: Int) -> UInt32 {
        let b = startIndex + off
        return UInt32(self[b])
            | (UInt32(self[b + 1]) << 8)
            | (UInt32(self[b + 2]) << 16)
            | (UInt32(self[b + 3]) << 24)
    }
}

/// TCP-сокет с таймаутами (POSIX sockets, работает и на iOS, и на macOS для тестов).
final class AdbSocket: AdbByteStream {
    private var fd: Int32 = -1

    init(host: String, port: UInt16, connectTimeout: TimeInterval = 8) throws {
        let f = socket(AF_INET, SOCK_STREAM, 0)
        if f < 0 {
            throw AdbError.connection("Не удалось создать сокет: \(String(cString: strerror(errno)))")
        }
        fd = f
        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        if inet_pton(AF_INET, host, &addr.sin_addr) != 1 {
            // Не IP — пробуем разрешить имя (например, mDNS-хост вида android-xxx.local.)
            var hints = addrinfo()
            hints.ai_family = AF_INET
            hints.ai_socktype = SOCK_STREAM
            var res: UnsafeMutablePointer<addrinfo>?
            let gr = getaddrinfo(host, nil, &hints, &res)
            guard gr == 0, let first = res else {
                close()
                throw AdbError.connection("Неверный IP-адрес или имя хоста: «\(host)»")
            }
            defer { freeaddrinfo(res) }
            if let sa = first.pointee.ai_addr {
                sa.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { sin in
                    addr.sin_addr = sin.pointee.sin_addr
                }
            } else {
                close()
                throw AdbError.connection("Не удалось разрешить имя: «\(host)»")
            }
        }

        let flags = fcntl(fd, F_GETFL, 0)
        fcntl(fd, F_SETFL, flags | O_NONBLOCK)
        let rc: Int32 = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                Darwin.connect(fd, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        if rc != 0 {
            if errno != EINPROGRESS {
                let e = errno
                close()
                throw AdbError.connection("Не удалось подключиться к \(host):\(port): \(String(cString: strerror(e)))")
            }
            var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
            let pr = poll(&pfd, 1, Int32(connectTimeout * 1000))
            if pr <= 0 {
                close()
                throw AdbError.connection("Таймаут подключения к \(host):\(port). Проверьте, что шлем и iPhone в одной Wi-Fi сети и ADB по Wi-Fi включён.")
            }
            var soErr: Int32 = 0
            var len = socklen_t(MemoryLayout<Int32>.size)
            getsockopt(fd, SOL_SOCKET, SO_ERROR, &soErr, &len)
            if soErr != 0 {
                close()
                throw AdbError.connection("Не удалось подключиться к \(host):\(port): \(String(cString: strerror(soErr)))")
            }
        }
        fcntl(fd, F_SETFL, flags)
        setTimeout(30)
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

    func readExact(_ n: Int) throws -> Data {
        if n == 0 { return Data() }
        var data = Data(count: n)
        var got = 0
        try data.withUnsafeMutableBytes { (raw: UnsafeMutableRawBufferPointer) in
            guard let base = raw.baseAddress else { return }
            while got < n {
                let r = recv(fd, base + got, n - got, 0)
                if r < 0 {
                    if errno == EINTR { continue }
                    let e = errno
                    if e == EAGAIN || e == EWOULDBLOCK { throw AdbError.timeout("Таймаут ADB-операции") }
                    throw AdbError.connection("Ошибка чтения: \(String(cString: strerror(e)))")
                }
                if r == 0 { throw AdbError.connection("Шлем закрыл соединение") }
                got += r
            }
        }
        return data
    }

    func writeAll(_ data: Data) throws {
        if data.isEmpty { return }
        var sent = 0
        try data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            guard let base = raw.baseAddress else { return }
            while sent < data.count {
                let r = send(fd, base + sent, data.count - sent, 0)
                if r < 0 {
                    if errno == EINTR { continue }
                    let e = errno
                    if e == EAGAIN || e == EWOULDBLOCK { throw AdbError.timeout("Таймаут записи в ADB") }
                    throw AdbError.connection("Ошибка записи: \(String(cString: strerror(e)))")
                }
                sent += r
            }
        }
    }

    func close() {
        if fd >= 0 {
            Darwin.close(fd)
            fd = -1
        }
    }

    /// Передаёт владение файловым дескриптором (для апгрейда до TLS).
    func takeFD() -> Int32 {
        let f = fd
        fd = -1
        return f
    }

    deinit {
        if fd >= 0 { Darwin.close(fd) }
    }
}
