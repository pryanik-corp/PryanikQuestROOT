import Foundation

struct AdbMdnsService: Equatable {
    let name: String
    let host: String
    let port: UInt16

    var address: String { "\(host):\(port)" }
}

/// Поиск шлема в локальной сети по Bonjour/mDNS:
///  · _adb-tls-pairing._tcp — порт для сопряжения по 6-значному коду (виден, пока на шлеме открыт диалог «Сопряжение по коду»);
///  · _adb-tls-connect._tcp — порт защищённого ADB (STLS/TLS 1.3) после сопряжения.
final class AdbServiceBrowser: NSObject, NetServiceBrowserDelegate, NetServiceDelegate {
    static let pairingType = "_adb-tls-pairing._tcp."
    static let connectType = "_adb-tls-connect._tcp."

    let type: String

    /// Вызывается на главном потоке при изменении списка найденных сервисов.
    var onChange: (([AdbMdnsService]) -> Void)?

    private let browser = NetServiceBrowser()
    private let lock = NSLock()
    private var resolving: [String: NetService] = [:]
    private var found: [String: AdbMdnsService] = [:]
    private var latestValue: AdbMdnsService?
    private var running = false

    init(type: String) {
        self.type = type
        super.init()
    }

    /// Последний найденный сервис (потокобезопасно, для фоновой очереди).
    var latest: AdbMdnsService? {
        lock.lock()
        defer { lock.unlock() }
        return latestValue
    }

    deinit {
        browser.stop()
    }

    func start() {
        if running { browser.stop() }
        running = true
        browser.delegate = self
        browser.searchForServices(ofType: type, inDomain: "local.")
    }

    func stop() {
        running = false
        browser.stop()
        lock.lock()
        resolving.removeAll()
        found.removeAll()
        latestValue = nil
        lock.unlock()
    }

    // MARK: - NetServiceBrowserDelegate

    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        guard running else { return }
        service.delegate = self
        resolving[service.name] = service
        service.resolve(withTimeout: 6)
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        lock.lock()
        found.removeValue(forKey: service.name)
        resolving.removeValue(forKey: service.name)
        latestValue = found.values.sorted { $0.name < $1.name }.first
        let list = Array(found.values).sorted { $0.name < $1.name }
        lock.unlock()
        DispatchQueue.main.async { [weak self] in
            self?.onChange?(list)
        }
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
        DispatchQueue.main.async { [weak self] in
            self?.onChange?([])
        }
    }

    // MARK: - NetServiceDelegate

    func netServiceDidResolveAddress(_ sender: NetService) {
        guard running else { return }
        let host = AdbServiceBrowser.ipv4(from: sender.addresses) ?? {
            var h = sender.hostName ?? ""
            if h.hasSuffix(".") { h.removeLast() }
            return h
        }()
        guard !host.isEmpty, sender.port > 0, sender.port <= Int(UInt16.max) else { return }
        let svc = AdbMdnsService(name: sender.name, host: host, port: UInt16(sender.port))
        lock.lock()
        resolving.removeValue(forKey: sender.name)
        found[sender.name] = svc
        latestValue = found.values.sorted { $0.name < $1.name }.first
        let list = Array(found.values).sorted { $0.name < $1.name }
        lock.unlock()
        DispatchQueue.main.async { [weak self] in
            self?.onChange?(list)
        }
    }

    func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
        lock.lock()
        resolving.removeValue(forKey: sender.name)
        lock.unlock()
    }

    // MARK: - адреса

    private static func ipv4(from addresses: [Data]?) -> String? {
        guard let addresses = addresses else { return nil }
        for data in addresses {
            guard data.count >= MemoryLayout<sockaddr_in>.size else { continue }
            var addr = sockaddr_in()
            data.withUnsafeBytes { raw in
                memcpy(&addr, raw.baseAddress!, MemoryLayout<sockaddr_in>.size)
            }
            guard addr.sin_family == sa_family_t(AF_INET) else { continue }
            var buf = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let rc = withUnsafePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    getnameinfo($0, socklen_t(MemoryLayout<sockaddr_in>.size),
                                &buf, socklen_t(buf.count), nil, 0, NI_NUMERICHOST)
                }
            }
            if rc == 0 {
                let s = String(cString: buf)
                if !s.isEmpty { return s }
            }
        }
        return nil
    }
}
