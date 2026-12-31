import CNIOBoringSSL
import Foundation

// macOS-харнесс для проверки ядра iOS-приложения без iPhone:
//   pqtest --pubkey <file>              — выгрузить adb-публичный ключ (для проверки mock-сервером)
//   pqtest --pair <host> <port> <code>  — сопрячься с mock pairing-сервером по коду
//   pqtest --pair-server <port> <code>  — mock pairing-сервер (TLS 1.3 + SPAKE2 + AES-GCM)
//   pqtest <host> <port> <payloadDir>   — подключиться к мок-adbd и выполнить всю цепочку root
let args = CommandLine.arguments

if args.count >= 3 && args[1] == "--pubkey" {
    do {
        let payload = try AdbIdentity.publicKeyPayload()
        try payload.write(to: URL(fileURLWithPath: args[2]))
        print("pubkey payload written: \(payload.count) bytes")
        exit(0)
    } catch {
        print("ERROR: \(error.localizedDescription)")
        exit(1)
    }
}

if args.count >= 5 && args[1] == "--pair" {
    let host = args[2]
    guard let port = UInt16(args[3]) else { print("ERROR: bad port"); exit(2) }
    let code = args[4]
    do {
        let guid = try WadbPairing.pair(host: host, port: port, code: code) { line in
            print("[client] \(line)")
        }
        print("PAIR_OK guid=\(guid)")
        exit(0)
    } catch {
        print("ERROR: \(error.localizedDescription)")
        exit(1)
    }
}

if args.count >= 4 && args[1] == "--pair-server" {
    guard let port = UInt16(args[2]) else { print("ERROR: bad port"); exit(2) }
    let code = args[3]
    do {
        try runMockPairingServer(port: port, code: code)
        exit(0)
    } catch {
        print("SERVER ERROR: \(error.localizedDescription)")
        exit(1)
    }
}

let secureMode = args.count >= 5 && args[1] == "--secure"
guard args.count >= 4 else {
    print("usage: pqtest [--secure] <host> <port> <payloadDir>")
    exit(2)
}
let argOff = secureMode ? 1 : 0
let host = args[1 + argOff]
let port = UInt16(args[2 + argOff]) ?? 5555
let payloadDir = URL(fileURLWithPath: args[3 + argOff])

let client = AdbClient(host: host, port: port)
do {
    let logLine: (String) -> Void = { line in
        print(line)
        fflush(stdout)
    }
    if secureMode {
        try client.openSecure(log: logLine)
    } else {
        try client.open(log: logLine)
    }
    print("[test] ADB подключён к \(host):\(port)")
    let rc = RootFlow(client: client, payloadDir: payloadDir) { line in
        print(line)
        fflush(stdout)
    }.run()
    client.close()
    exit(rc)
} catch {
    print("ERROR: \(error.localizedDescription)")
    exit(1)
}

// MARK: - Mock pairing server (для проверки протокола сопряжения)

func runMockPairingServer(port: UInt16, code: String) throws {
    let lfd = socket(AF_INET, SOCK_STREAM, 0)
    guard lfd >= 0 else { throw AdbError.connection("socket failed") }
    var yes: Int32 = 1
    setsockopt(lfd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
    var addr = sockaddr_in()
    addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
    addr.sin_family = sa_family_t(AF_INET)
    addr.sin_port = port.bigEndian
    addr.sin_addr.s_addr = inet_addr("0.0.0.0")
    let brc = withUnsafePointer(to: &addr) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(lfd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
    }
    guard brc == 0, listen(lfd, 4) == 0 else { Darwin.close(lfd); throw AdbError.connection("bind/listen failed: \(String(cString: strerror(errno)))") }
    print("[server] listening on 0.0.0.0:\(port), code=\(code)")
    fflush(stdout)
    let cfd = accept(lfd, nil, nil)
    Darwin.close(lfd)
    guard cfd >= 0 else { throw AdbError.connection("accept failed") }

    let identity = try TlsIdentity.load()
    let tls = try TlsChannel(fd: cfd, identity: identity, server: true, name: "Pairing TLS server")
    print("[server] TLS 1.3 handshake OK")
    let exported = try tls.exportKeyingMaterial(label: Data("adb-label\0".utf8), length: 64)
    var password = Data(code.utf8)
    password.append(exported)

    let clientName = Array("adb pair client\0".utf8)
    let serverName = Array("adb pair server\0".utf8)
    let spake: OpaquePointer? = serverName.withUnsafeBufferPointer { sp in
        clientName.withUnsafeBufferPointer { cp in
            SPAKE2_CTX_new(spake2_role_bob, sp.baseAddress, sp.count, cp.baseAddress, cp.count)
        }
    }
    guard let ctx = spake else { throw AdbError.auth("SPAKE2_CTX_new failed") }
    defer { SPAKE2_CTX_free(ctx) }

    var msg = [UInt8](repeating: 0, count: 64)
    var msgLen = 0
    let genOK: Int32 = password.withUnsafeBytes { pw in
        SPAKE2_generate_msg(ctx, &msg, &msgLen, 32, pw.bindMemory(to: UInt8.self).baseAddress, pw.count)
    }
    guard genOK == 1, msgLen == 32 else { throw AdbError.auth("server SPAKE2_generate_msg failed") }
    try WadbPairing.writePacket(tls, type: 0, payload: Data(msg[0..<msgLen]))
    let clientMsg = try WadbPairing.readPacket(tls, expectedType: 0, expectedSize: 32)
    var keyMat = [UInt8](repeating: 0, count: 64)
    var keyLen = 0
    let procOK: Int32 = clientMsg.withUnsafeBytes { tp in
        SPAKE2_process_msg(ctx, &keyMat, &keyLen, 64, tp.bindMemory(to: UInt8.self).baseAddress, clientMsg.count)
    }
    guard procOK == 1, keyLen > 0 else { throw AdbError.auth("server SPAKE2_process_msg failed") }
    let aesKey = WadbPairing.deriveKey(Data(keyMat.prefix(keyLen)))

    let encClient = try WadbPairing.readPacket(tls, expectedType: 1, expectedSize: WadbPairing.peerInfoSize + WadbPairing.gcmTagSize)
    let clientInfo = try WadbPairing.aesOpen(encClient, key: aesKey)
    guard clientInfo.count == WadbPairing.peerInfoSize, clientInfo[0] == WadbPairing.hostKeyType else {
        throw AdbError.auth("server: bad clientInfo")
    }
    let payload = Data(clientInfo[1...])
    let cstr = payload.prefix { $0 != 0 }
    let text = String(data: cstr, encoding: .utf8) ?? ""
    let parts = text.split(separator: " ", maxSplits: 1)
    let keyB64 = parts.first.map(String.init) ?? ""
    let keyBytes = Data(base64Encoded: keyB64) ?? Data()
    let name = parts.count > 1 ? String(parts[1]) : ""
    print("[server] clientInfo OK: key=\(keyBytes.count) bytes, name=\(name)")
    guard keyBytes.count == 524 else { throw AdbError.auth("server: unexpected key size") }

    let guid = "MOCK-GUID-123456"
    var peerInfo = Data(count: WadbPairing.peerInfoSize)
    peerInfo[0] = WadbPairing.deviceGuidType
    let g = Array(guid.utf8)
    peerInfo.replaceSubrange(1..<(1 + g.count), with: g)
    let encPeer = try WadbPairing.aesSeal(peerInfo, key: aesKey)
    try WadbPairing.writePacket(tls, type: 1, payload: encPeer)
    print("[server] peerInfo sent, guid=\(guid)")
    fflush(stdout)
    tls.close()
}
