import Foundation

struct AdbPacket {
    let type: UInt32
    let arg0: UInt32
    let arg1: UInt32
    let data: Data
}

struct AdbStream {
    let local: UInt32
    let remote: UInt32
}

/// Минимальный ADB-транспорт (plain TCP, как adb по Wi-Fi на порту 5555):
/// CNXN, AUTH (RSA), OPEN/OKAY/WRTE/CLSE, shell v2, sync SEND.
final class AdbWire {
    static let CNXN: UInt32 = 0x4e584e43
    static let AUTH: UInt32 = 0x48545541
    static let OPEN: UInt32 = 0x4e45504f
    static let OKAY: UInt32 = 0x59414b4f
    static let CLSE: UInt32 = 0x45534c43
    static let WRTE: UInt32 = 0x45545257
    static let STLS: UInt32 = 0x534c5453
    static let VERSION: UInt32 = 0x01000001
    static let MAX_DATA: UInt32 = 262144

    let sock: AdbByteStream
    private var nextStream: UInt32 = 1
    private(set) var peerMax: UInt32 = MAX_DATA
    private var pending: [Data] = []

    init(sock: AdbByteStream) {
        self.sock = sock
    }

    func close() {
        sock.close()
    }

    // MARK: - низкий уровень

    private func checksum(_ data: Data) -> UInt32 {
        var sum: UInt32 = 0
        for b in data { sum = sum &+ UInt32(b) }
        return sum
    }

    func send(_ type: UInt32, _ a0: UInt32, _ a1: UInt32, _ data: Data = Data()) throws {
        var header = Data(capacity: 24)
        header.appendLE(type)
        header.appendLE(a0)
        header.appendLE(a1)
        header.appendLE(UInt32(data.count))
        header.appendLE(checksum(data))
        header.appendLE(~type)
        try sock.writeAll(header)
        if !data.isEmpty { try sock.writeAll(data) }
    }

    func receive() throws -> AdbPacket {
        let h = try sock.readExact(24)
        let type = h.leU32(0)
        let a0 = h.leU32(4)
        let a1 = h.leU32(8)
        let len = h.leU32(12)
        let crc = h.leU32(16)
        let magic = h.leU32(20)
        if magic != ~type || len > AdbWire.MAX_DATA {
            throw AdbError.wire("Некорректный ADB-пакет")
        }
        let data = len > 0 ? try sock.readExact(Int(len)) : Data()
        if crc != 0 && crc != checksum(data) {
            throw AdbError.wire("Неверная контрольная сумма ADB-пакета")
        }
        return AdbPacket(type: type, arg0: a0, arg1: a1, data: data)
    }

    static let STLS_VERSION: UInt32 = 0x01000000

    /// WADB requestTls(): plain CNXN -> ждём STLS -> отвечаем STLS, затем TLS-рукопожатие.
    func requestTls() throws {
        let banner = Data("host::features=shell_v2\0".utf8)
        try send(AdbWire.CNXN, AdbWire.VERSION, AdbWire.MAX_DATA, banner)
        let p = try receive()
        guard p.type == AdbWire.STLS, p.arg0 == AdbWire.STLS_VERSION, p.data.isEmpty else {
            throw AdbError.wire("Шлем не предложил защищённое соединение (STLS).")
        }
        try send(AdbWire.STLS, AdbWire.STLS_VERSION, 0, Data())
    }

    /// WADB acceptConnection(): после TLS-рукопожатия шлем сам присылает CNXN-баннер
    /// (в AOSP adbd_wifi_secure_connect -> send_connect; хост после handshake ждёт CNXN и
    /// ничего не отправляет: его CNXN уже ушёл до STLS).
    func acceptConnection() throws {
        let p = try receive()
        var banner = String(decoding: p.data, as: UTF8.self)
        while banner.hasSuffix("\0") { banner.removeLast() }
        let afterSep = banner.components(separatedBy: "::").dropFirst().joined(separator: "::")
        var feats: [String] = []
        for part in afterSep.split(separator: ";") {
            if part.hasPrefix("features=") {
                feats = part.dropFirst("features=".count).split(separator: ",").map { String($0) }
                break
            }
        }
        guard p.type == AdbWire.CNXN, p.arg0 >= AdbWire.VERSION, p.arg1 >= 4096,
              banner.hasPrefix("device::"), feats.contains("shell_v2") else {
            throw AdbError.wire("Шлем не принял shell-v2 соединение (ключ не сопряжён?)")
        }
        peerMax = min(AdbWire.MAX_DATA, p.arg1)
    }

    // MARK: - рукопожатие и авторизация

    func connect(log: @escaping (String) -> Void) throws {
        try send(AdbWire.CNXN, AdbWire.VERSION, AdbWire.MAX_DATA, Data("host::features=shell_v2,cmd\0".utf8))
        var sentPubKey = false
        var authed = false
        while !authed {
            let p = try receive()
            switch p.type {
            case AdbWire.AUTH:
                if p.arg0 == 1 { // TOKEN
                    let sig = try AdbIdentity.signToken(p.data)
                    try send(AdbWire.AUTH, 2, 0, sig)
                } else if p.arg0 == 3 { // RSAPUBLICKEY
                    if sentPubKey {
                        throw AdbError.auth("Шлем отклонил ключ. Проверьте запрос отладки на шлеме и повторите.")
                    }
                    sentPubKey = true
                    log("Подтвердите отладку на шлеме: в окне «Разрешить отладку…» нажмите «Разрешить».")
                    sock.setTimeout(120)
                    try send(AdbWire.AUTH, 3, 0, try AdbIdentity.publicKeyPayload())
                } else {
                    throw AdbError.auth("Неизвестный ADB AUTH-запрос (\(p.arg0))")
                }
            case AdbWire.CNXN:
                let banner = String(decoding: p.data, as: UTF8.self)
                guard banner.hasPrefix("device::") else {
                    throw AdbError.wire("Шлем не принял подключение: \(banner.prefix(80))")
                }
                if p.arg0 < AdbWire.VERSION {
                    throw AdbError.wire("Слишком старая версия ADB-протокола на шлеме")
                }
                let features = AdbWire.features(fromBanner: banner)
                guard features.contains("shell_v2") else {
                    throw AdbError.wire("Шлем не поддерживает shell_v2")
                }
                peerMax = min(AdbWire.MAX_DATA, max(4096, p.arg1))
                authed = true
            default:
                throw AdbError.wire("Неожиданный пакет ADB (0x\(String(p.type, radix: 16))) до завершения рукопожатия")
            }
        }
        sock.setTimeout(30)
    }

    static func features(fromBanner banner: String) -> Set<String> {
        var result = Set<String>()
        for part in banner.split(separator: ";") {
            let s = part.trimmingCharacters(in: CharacterSet(charactersIn: "\0"))
            if s.hasPrefix("features=") {
                for f in s.dropFirst("features=".count).split(separator: ",") {
                    result.insert(String(f).trimmingCharacters(in: CharacterSet(charactersIn: "\0")))
                }
            }
        }
        return result
    }

    // MARK: - потоки

    func openStream(_ service: String) throws -> AdbStream {
        var payload = Data(service.utf8)
        payload.append(0)
        guard payload.count <= Int(peerMax) else { throw AdbError.stream("Слишком длинный ADB-запрос") }
        let local = nextStream
        nextStream += 1
        try send(AdbWire.OPEN, local, 0, payload)
        while true {
            let p = try receive()
            if p.arg1 == local {
                if p.type == AdbWire.OKAY && p.arg0 != 0 {
                    return AdbStream(local: local, remote: p.arg0)
                }
                if p.type == AdbWire.CLSE {
                    throw AdbError.stream("Шлем отклонил ADB-сервис «\(service)»")
                }
                throw AdbError.wire("Неожиданный ответ на OPEN (0x\(String(p.type, radix: 16)))")
            }
        }
    }

    enum StreamEvent {
        case data(Data)
        case ack
        case closed
    }

    func readStreamEvent(_ st: AdbStream) throws -> StreamEvent {
        if !pending.isEmpty {
            return .data(pending.removeFirst())
        }
        while true {
            let p = try receive()
            if p.arg1 != st.local { continue }
            if p.arg0 != st.remote {
                if p.type == AdbWire.CLSE && p.arg0 == 0 {
                    try? send(AdbWire.CLSE, st.local, st.remote)
                    return .closed
                }
                continue
            }
            switch p.type {
            case AdbWire.CLSE:
                try? send(AdbWire.CLSE, st.local, st.remote)
                return .closed
            case AdbWire.WRTE:
                try send(AdbWire.OKAY, st.local, st.remote)
                return .data(p.data)
            case AdbWire.OKAY:
                return .ack
            default:
                continue
            }
        }
    }

    /// Отправляет данные в поток WRTE-пакетами, не дожидаясь OKAY.
    func writeRaw(_ st: AdbStream, _ data: Data) throws {
        let chunkSize = Int(peerMax)
        if data.isEmpty { return }
        var off = 0
        while off < data.count {
            let end = min(off + chunkSize, data.count)
            let chunk = data.subdata(in: off..<end)
            try send(AdbWire.WRTE, st.local, st.remote, chunk)
            off = end
        }
    }

    func closeStream(_ st: AdbStream) {
        try? send(AdbWire.CLSE, st.local, st.remote, Data())
    }

    // MARK: - shell v2

    func shell(_ command: String, timeout: TimeInterval) throws -> (stdout: String, stderr: String, exit: Int32) {
        var payload = command.data(using: .utf8) ?? Data()
        payload = payload.filter { $0 != 0 }
        if payload.count > 4000 { payload = payload.prefix(4000) }
        let cmd = String(decoding: payload, as: UTF8.self)
        sock.setTimeout(timeout)
        defer { sock.setTimeout(30) }

        let st = try openStream("shell,v2,raw:" + cmd)
        // закрываем stdin: shell-v2 пакет CLOSE_STDIN (id=4, len=0)
        try writeRaw(st, Data([4, 0, 0, 0, 0]))

        var parser = ShellParser()
        while true {
            let ev = try readStreamEvent(st)
            switch ev {
            case .data(let d):
                try parser.feed(d)
            case .ack:
                continue
            case .closed:
                return try parser.result()
            }
        }
    }

    // MARK: - sync SEND (push файла)

    func pushData(_ data: Data, remotePath: String, mode: UInt32 = 0o100644) throws {
        sock.setTimeout(90)
        defer { sock.setTimeout(30) }

        let st = try openStream("sync:")
        let spec = "\(remotePath),\(mode)"
        var req = Data("SEND".utf8)
        req.appendLE(UInt32(spec.utf8.count))
        req.append(Data(spec.utf8))
        try writeRaw(st, req)

        let chunkSize = 65536
        var off = 0
        while off < data.count {
            let end = min(off + chunkSize, data.count)
            let chunk = data.subdata(in: off..<end)
            var d = Data("DATA".utf8)
            d.appendLE(UInt32(chunk.count))
            d.append(chunk)
            try writeRaw(st, d)
            off = end
        }
        var done = Data("DONE".utf8)
        done.appendLE(0) // mtime
        try writeRaw(st, done)

        // читаем ответ: "OKAY" (4 байта) либо "FAIL" + len + message; попутно пропускаем OKAY-подтверждения WRTE
        var resp = Data()
        var streamClosed = false
        while true {
            if resp.count >= 4 && String(decoding: resp.prefix(4), as: UTF8.self) == "OKAY" {
                break
            }
            if resp.count >= 8 && String(decoding: resp.prefix(4), as: UTF8.self) == "FAIL" {
                let len = Int(resp.leU32(4))
                if resp.count >= 8 + len {
                    let msg = String(decoding: resp.subdata(in: 8..<(8 + len)), as: UTF8.self)
                    throw AdbError.stream("adb push не удался (\(remotePath)): \(msg)")
                }
            }
            if streamClosed { throw AdbError.stream("adb push прерван (\(remotePath))") }
            let ev = try readStreamEvent(st)
            switch ev {
            case .data(let d):
                resp.append(d)
            case .ack:
                continue
            case .closed:
                streamClosed = true
            }
        }
        try? writeRaw(st, Data("QUIT".utf8))
        closeStream(st)
    }
}

/// Разбор stdout/stderr/exit для shell,v2 (аналог ShellOutput.java).
struct ShellParser {
    let limit = 4 * 1024 * 1024
    private(set) var stdout = Data()
    private(set) var stderr = Data()
    private(set) var exitCode: Int32?
    private var header: [UInt8] = []
    private var channel: UInt8 = 0
    private var remaining = 0

    mutating func feed(_ data: Data) throws {
        let bytes = [UInt8](data)
        var i = 0
        while i < bytes.count {
            if exitCode != nil { throw AdbError.stream("Неожиданные данные после завершения shell") }
            if remaining == 0 {
                let need = 5 - header.count
                let take = min(need, bytes.count - i)
                header.append(contentsOf: bytes[i..<(i + take)])
                i += take
                if header.count < 5 { return }
                channel = header[0]
                remaining = Int(UInt32(header[1]) | (UInt32(header[2]) << 8) | (UInt32(header[3]) << 16) | (UInt32(header[4]) << 24))
                header.removeAll(keepingCapacity: true)
                if channel < 1 || channel >= 4 || remaining < 0 || (channel == 3 && remaining != 1) {
                    throw AdbError.stream("Некорректный shell-v2 кадр")
                }
            }
            let take = min(remaining, bytes.count - i)
            if take > 0 {
                let chunk = Data(bytes[i..<(i + take)])
                if channel == 3 {
                    exitCode = Int32(bytes[i])
                } else {
                    let room = max(0, limit - stdout.count - stderr.count)
                    let store = chunk.prefix(room)
                    if channel == 1 { stdout.append(store) } else { stderr.append(store) }
                }
                i += take
                remaining -= take
            }
        }
    }

    func result() throws -> (stdout: String, stderr: String, exit: Int32) {
        if remaining != 0 || !header.isEmpty {
            throw AdbError.stream("Незавершённый shell-v2 кадр")
        }
        guard let code = exitCode else {
            throw AdbError.stream("Shell закрылся без кода возврата")
        }
        return (String(decoding: stdout, as: UTF8.self), String(decoding: stderr, as: UTF8.self), code)
    }
}

/// Высокоуровневый клиент: подключение к шлему по Wi-Fi и выполнение команд.
final class AdbClient {
    let host: String
    let port: UInt16
    private var wire: AdbWire?

    init(host: String, port: UInt16) {
        self.host = host
        self.port = port
    }

    var isOpen: Bool { wire != nil }

    func open(log: @escaping (String) -> Void) throws {
        close()
        let sock = try AdbSocket(host: host, port: port, connectTimeout: 8)
        let w = AdbWire(sock: sock)
        do {
            try w.connect(log: log)
        } catch {
            sock.close()
            throw error
        }
        wire = w
    }

    /// Защищённое подключение к порту _adb-tls-connect._tcp (после сопряжения по коду):
    /// plain CNXN → STLS → TLS 1.3 с нашим сертификатом → CNXN шлема → shell/sync по TLS.
    func openSecure(log: @escaping (String) -> Void) throws {
        close()
        let sock = try AdbSocket(host: host, port: port, connectTimeout: 8)
        do {
            let plain = AdbWire(sock: sock)
            try plain.requestTls()
            log("STLS согласован со шлемом, выполняю TLS 1.3 рукопожатие…")
            let identity = try TlsIdentity.load()
            let fd = sock.takeFD()
            let tls = try TlsChannel(fd: fd, identity: identity, name: "ADB TLS")
            log("TLS 1.3 установлен, жду CNXN-баннер шлема…")
            let w = AdbWire(sock: tls)
            try w.acceptConnection()
            log("Защищённый ADB-канал готов (shell_v2 по TLS).")
            wire = w
        } catch {
            sock.close()
            throw error
        }
    }

    func close() {
        wire?.close()
        wire = nil
    }

    func shell(_ command: String, timeout: TimeInterval = 30) throws -> (stdout: String, stderr: String, exit: Int32) {
        guard let w = wire else { throw AdbError.connection("ADB не подключён") }
        return try w.shell(command, timeout: timeout)
    }

    func pushData(_ data: Data, remotePath: String) throws {
        guard let w = wire else { throw AdbError.connection("ADB не подключён") }
        try w.pushData(data, remotePath: remotePath)
    }
}
