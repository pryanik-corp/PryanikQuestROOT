import Foundation
import AppKit
import Combine

final class AppModel: ObservableObject {
    @Published var status: String = "none"          // none | unauthorized | offline | device
    @Published var info: [String: String] = [:]
    @Published var serial: String = ""
    @Published var wifiSerial: String = ""
    @Published var logs: [String] = []
    @Published var busy: Bool = false
    @Published var pulseIndex: Int = 0
    @Published var showWifiDialog: Bool = false
    @Published var wifiIP: String = ""
    @Published var releaseTag: String? = nil

    let adbPath: String
    let payloadDir: URL

    private let queue = DispatchQueue(label: "quest.poll")
    private var pollTimer: DispatchSourceTimer?
    private var pulseTimer: DispatchSourceTimer?
    private let busyLock = NSLock()
    private var busyValue = false

    private var lastStatus: String? = nil
    private var lastSerial: String? = nil

    private var relTag: String? = nil
    private var relVer: [Int] = []
    private var relURL: String? = nil
    private var relAt: Date = .distantPast
    private var relLoading = false
    private var installing = false
    private var lastInstall: (serial: String, tag: String, at: Date)? = nil

    init() {
        adbPath = Adb.locate()
        payloadDir = AppModel.locatePayload()
    }

    static func locatePayload() -> URL {
        let fm = FileManager.default
        if let res = Bundle.main.resourceURL {
            let p = res.appendingPathComponent("payload")
            if fm.fileExists(atPath: p.path) { return p }
        }
        // запуск из исходников: ищем payload рядом с макаппом/корнем репозитория
        let exe = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath().deletingLastPathComponent()
        var dir = exe
        for _ in 0..<5 {
            let cand = dir.appendingPathComponent("payload")
            if fm.fileExists(atPath: cand.path) { return cand }
            dir = dir.deletingLastPathComponent()
        }
        return (Bundle.main.resourceURL ?? exe).appendingPathComponent("payload")
    }

    // MARK: - таймеры

    func start() {
        appendLog("[UI] Готов. Подключите шлем по USB и разрешите отладку.")
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now() + 0.1, repeating: 2.2)
        t.setEventHandler { [weak self] in self?.pollOnce() }
        t.resume()
        pollTimer = t

        let p = DispatchSource.makeTimerSource(queue: .main)
        p.schedule(deadline: .now() + 0.26, repeating: 0.26)
        p.setEventHandler { [weak self] in
            guard let self = self else { return }
            self.pulseIndex = (self.pulseIndex + 1) % 6
        }
        p.resume()
        pulseTimer = p
    }

    func stop() {
        pollTimer?.cancel()
        pulseTimer?.cancel()
    }

    private func isBusy() -> Bool {
        busyLock.lock()
        defer { busyLock.unlock() }
        return busyValue
    }

    private func setBusy(_ v: Bool) {
        busyLock.lock()
        busyValue = v
        busyLock.unlock()
        if Thread.isMainThread { busy = v } else { DispatchQueue.main.async { self.busy = v } }
    }

    // MARK: - опрос ADB

    private func pollOnce() {
        if isBusy() { return }
        let snap = collectState(adbPath: adbPath)
        DispatchQueue.main.async { [weak self] in
            guard let self = self, !self.busy else { return }
            self.apply(snap)
        }
    }

    func refreshNow() {
        queue.async { [weak self] in self?.pollOnce() }
    }

    func onRefresh() {
        appendLog("[UI] Обновляю состояние…")
        refreshNow()
    }

    private func apply(_ snap: QuestSnapshot) {
        let status = snap.status
        let info = snap.info
        let serial = snap.serial

        if status == "device" && (lastStatus != "device" || lastSerial != serial) {
            appendLog("[UI] Шлем подключён: \(serial)  ·  Boot \(String((info["BOOT_ID"] ?? "").prefix(8)))")
        } else if status != "device" && lastStatus == "device" {
            appendLog("[UI] Шлем отключён.")
        } else if status == "unauthorized" && lastStatus != "unauthorized" {
            appendLog("[UI] Шлем найден, но USB-отладка не разрешена на шлеме.")
        }
        lastStatus = status
        lastSerial = status == "device" ? serial : nil

        self.status = status
        self.info = info
        self.serial = serial
        self.wifiSerial = status == "device" ? snap.wifiSerial : ""

        if status == "device" {
            maybeUpdateApp(serial: serial, ver: info["QROOT_VER"] ?? "")
        }
    }

    // MARK: - лог

    func appendLog(_ text: String) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { self.appendLog(text) }
            return
        }
        for part in text.components(separatedBy: "\n") {
            logs.append(part)
        }
        if logs.count > 1600 {
            logs.removeFirst(logs.count - 1600)
        }
    }

    func copyLog() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(logs.joined(separator: "\n"), forType: .string)
    }

    // MARK: - запуск root

    func requestRoot(mode: String) {
        if busy { return }
        if status != "device" {
            appendLog("[UI] Шлем не подключён — root не запускаю.")
            return
        }
        if mode == "usb" {
            startRoot(mode: "usb", ip: nil)
            return
        }
        let wlan = (info["WLAN"] ?? "").components(separatedBy: "/").first ?? ""
        wifiIP = wlan
        showWifiDialog = true
    }

    func confirmWifiDialog() {
        let ip = wifiIP.trimmingCharacters(in: .whitespacesAndNewlines)
        showWifiDialog = false
        if ip.isEmpty {
            appendLog("[UI] IP не введён — отмена.")
            return
        }
        startRoot(mode: "wifi", ip: ip)
    }

    func cancelWifiDialog() {
        showWifiDialog = false
    }

    private func startRoot(mode: String, ip: String?) {
        if busy { return }
        setBusy(true)
        appendLog(String(repeating: "=", count: 66))
        appendLog("[UI] Запуск root -Mode \(mode)" + (ip.map { " -Ip " + $0 } ?? ""))

        let payload = payloadDir
        let adbPath = self.adbPath
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let runner = RootRunner(adbPath: adbPath, mode: mode, ip: ip ?? "", payloadDir: payload) { line in
                DispatchQueue.main.async { self?.appendLog(line) }
            }
            let rc = runner.run()
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.appendLog(String(repeating: "=", count: 66))
                if rc == 0 {
                    self.appendLog("[UI] Готово: код 0.")
                } else {
                    self.appendLog("[UI] Процесс завершился с кодом \(rc).")
                }
                self.setBusy(false)
                self.refreshNow()
            }
        }
    }

    // MARK: - обновление приложения на шлеме (GitHub Release)

    private func refreshRelease() {
        if relLoading { return }
        relLoading = true
        var req = URLRequest(url: AppConst.latestAPI, timeoutInterval: 10)
        req.setValue("PryanikQuestROOT-UI", forHTTPHeaderField: "User-Agent")
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        URLSession.shared.dataTask(with: req) { [weak self] data, _, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.relLoading = false
                self.relAt = Date()
                guard let data = data,
                      let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
                let tag = (obj["tag_name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                var url: String? = nil
                if let assets = obj["assets"] as? [[String: Any]] {
                    for a in assets {
                        if let name = (a["name"] as? String)?.lowercased(), name.hasSuffix(".apk"),
                           let u = a["browser_download_url"] as? String {
                            url = u
                            break
                        }
                    }
                }
                if !tag.isEmpty, let url = url {
                    let changed = tag != self.relTag
                    self.relTag = tag
                    self.relVer = parseVer(tag)
                    self.relURL = url
                    if changed {
                        self.releaseTag = tag
                        self.appendLog("[UI] GitHub: последний релиз \(tag)")
                    }
                }
            }
        }.resume()
    }

    private func maybeUpdateApp(serial: String, ver: String) {
        if installing || busy || serial.isEmpty { return }
        if Date().timeIntervalSince(relAt) > 300 { refreshRelease() }
        guard let tag = relTag, let url = relURL else { return }
        let outdated = ver.isEmpty || verLess(parseVer(ver), relVer)
        if !outdated { return }
        let now = Date()
        if let li = lastInstall, li.serial == serial, li.tag == tag, now.timeIntervalSince(li.at) < 120 { return }
        lastInstall = (serial, tag, now)
        installing = true
        let was = ver.isEmpty ? "не установлено" : "v" + ver
        appendLog("[UI] PryanikQuestROOT на шлеме: \(was) — качаю \(tag) с GitHub…")
        installApp(serial: serial, tag: tag, url: url)
    }

    private func installApp(serial: String, tag: String, url: String) {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self = self else { return }
            func ui(_ s: String) { DispatchQueue.main.async { self.appendLog(s) } }
            do {
                let fm = FileManager.default
                let base = try fm.url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                    .appendingPathComponent("PryanikQuestROOT")
                try fm.createDirectory(at: base, withIntermediateDirectories: true)
                let dst = base.appendingPathComponent("PryanikQuestROOT-\(tag).apk")
                let dstExists = fm.fileExists(atPath: dst.path)
                let dstSize = dstExists ? ((try? fm.attributesOfItem(atPath: dst.path)[.size] as? NSNumber)?.intValue ?? 0) : 0
                if !dstExists || dstSize == 0 {
                    let tmp = base.appendingPathComponent(dst.lastPathComponent + ".part")
                    var req = URLRequest(url: URL(string: url)!, timeoutInterval: 60)
                    req.setValue("PryanikQuestROOT-UI", forHTTPHeaderField: "User-Agent")
                    let sem = DispatchSemaphore(value: 0)
                    var dlError: Error? = nil
                    URLSession.shared.downloadTask(with: req) { loc, _, _ in
                        defer { sem.signal() }
                        guard let loc = loc else {
                            dlError = NSError(domain: "PryanikQuestROOT", code: 1,
                                              userInfo: [NSLocalizedDescriptionKey: "сервер не отдал файл"])
                            return
                        }
                        do {
                            if fm.fileExists(atPath: tmp.path) { try fm.removeItem(at: tmp) }
                            do { try fm.moveItem(at: loc, to: tmp) } catch { try fm.copyItem(at: loc, to: tmp) }
                            if fm.fileExists(atPath: dst.path) { try fm.removeItem(at: dst) }
                            try fm.moveItem(at: tmp, to: dst)
                        } catch {
                            dlError = error
                        }
                    }.resume()
                    sem.wait()
                    if let e = dlError { throw e }
                    let size = (try? fm.attributesOfItem(atPath: dst.path)[.size] as? NSNumber)?.intValue ?? 0
                    ui("[UI] Скачано: \(dst.lastPathComponent) (\(size) байт). Устанавливаю…")
                } else {
                    ui("[UI] Беру из кэша: \(dst.lastPathComponent). Устанавливаю…")
                }
                let out = Adb.run(self.adbPath, ["-s", serial, "install", "-r", dst.path], timeout: 180).output
                let ls = lines(out).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                let tail = ls.isEmpty ? "нет ответа" : ls.suffix(2).joined(separator: " | ")
                ui("[UI] Установка: \(tail)")
                if out.contains("Success") {
                    ui("[UI] PryanikQuestROOT \(tag) установлен на шлем.")
                    let g = Adb.run(self.adbPath, ["-s", serial, "shell", "pm", "grant", AppConst.appPkg, "android.permission.WRITE_SECURE_SETTINGS"], timeout: 30).output
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    ui("[UI] WRITE_SECURE_SETTINGS: \(g.isEmpty ? "выдано" : g)")
                }
            } catch {
                ui("[UI] Автообновление приложения не удалось: \(error.localizedDescription)")
            }
            DispatchQueue.main.async { self.installing = false }
            self.refreshNow()
        }
    }
}
