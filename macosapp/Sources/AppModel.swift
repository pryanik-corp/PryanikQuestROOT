import Foundation
import AppKit
import Combine

enum AppUpdateDialog: Equatable {
    case available(tag: String, assetURL: String?, htmlURL: String)
    case message(title: String, text: String)
}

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
    @Published var updateDialog: AppUpdateDialog? = nil
    @Published var updateDownloading: Bool = false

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
    private var relAssets: [String: String] = [:]
    private var relHTML: String = AppConst.releasesPage
    private var relAt: Date = .distantPast
    private var relLoading = false
    private var installing = false
    private var lastInstall: (serial: String, tag: String, at: Date)? = nil
    private var lastLoggedTag: String? = nil
    private var updateCheckRunning = false
    private var promptedTag: String? = nil

    /// Обновления ОС шлема заблокированы (persist.debug.oculus.* или com.oculus.updater отключён).
    var otaBlocked: Bool {
        let dis = (info["OTA_DISABLE"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let act = (info["OTA_ACTIVE"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let pkg = info["OTA_PKG"] ?? ""
        return dis == "1" || act == "true" || pkg.contains("com.oculus.updater")
    }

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

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.checkForAppUpdate(manual: false)
        }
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

    // MARK: - блокировка/возврат обновлений ОС шлема

    func toggleOTAUpdates() {
        guard !busy, status == "device", !serial.isEmpty else {
            appendLog("[UI] Шлем не подключён — блокировка обновлений недоступна.")
            return
        }
        let blocked = otaBlocked
        let serial = self.serial
        let adbPath = self.adbPath
        setBusy(true)
        appendLog(String(repeating: "=", count: 66))
        appendLog(blocked ? "[UI] Возвращаю обновления ОС…" : "[UI] Блокирую обновления ОС…")

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            func sh(_ cmd: String, _ timeout: Double = 20) -> String {
                Adb.run(adbPath, ["-s", serial, "shell", cmd], timeout: timeout).output
            }
            func prop(_ name: String) -> String {
                sh("getprop " + name, 10).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            func ui(_ s: String) { DispatchQueue.main.async { self.appendLog(s) } }
            var rc = 1
            if !blocked {
                let dis = prop("persist.debug.oculus.disableota")
                let act = prop("persist.debug.oculus.disable_active_ota_override")
                if dis == "1" && act.lowercased() == "true" {
                    ui("[UI] Обновления ОС уже заблокированы.")
                    rc = 0
                } else {
                    let out = sh("pm disable-user --user 0 com.oculus.updater")
                    for l in lines(out) where !l.trimmingCharacters(in: .whitespaces).isEmpty {
                        ui("    " + l.trimmingCharacters(in: .whitespaces))
                    }
                    if out.contains("new state: disabled") {
                        ui("[UI] Обновления ОС заблокированы (com.oculus.updater отключён).")
                        rc = 0
                    } else {
                        if out.contains("protected package") {
                            ui("[!] com.oculus.updater защищён (прошивка v83+) — пробую через root…")
                        }
                        let su = sh("su -c 'setprop persist.debug.oculus.disableota 1; setprop persist.debug.oculus.disable_active_ota_override true'")
                        for l in lines(su) where !l.trimmingCharacters(in: .whitespaces).isEmpty {
                            ui("    " + l.trimmingCharacters(in: .whitespaces))
                        }
                        let d2 = prop("persist.debug.oculus.disableota")
                        let a2 = prop("persist.debug.oculus.disable_active_ota_override")
                        if d2 == "1" && a2.lowercased() == "true" {
                            ui("[UI] Обновления ОС заблокированы (persist.debug.oculus.*).")
                            rc = 0
                        } else {
                            ui("[ОШИБКА] Не удалось заблокировать обновления: нужен root (PryanikQuestROOT).")
                            ui("    persist.debug.oculus.disableota = \(d2.isEmpty ? "(не задано)" : d2)")
                            ui("    persist.debug.oculus.disable_active_ota_override = \(a2.isEmpty ? "(не задано)" : a2)")
                        }
                    }
                }
            } else {
                let dis = prop("persist.debug.oculus.disableota")
                let act = prop("persist.debug.oculus.disable_active_ota_override")
                if dis == "1" || act.lowercased() == "true" {
                    let su = sh("su -c 'setprop persist.debug.oculus.disableota 0; setprop persist.debug.oculus.disable_active_ota_override false'")
                    for l in lines(su) where !l.trimmingCharacters(in: .whitespaces).isEmpty {
                        ui("    " + l.trimmingCharacters(in: .whitespaces))
                    }
                    let d2 = prop("persist.debug.oculus.disableota")
                    let a2 = prop("persist.debug.oculus.disable_active_ota_override")
                    if d2 == "1" || a2.lowercased() == "true" {
                        ui("[ОШИБКА] Не удалось сбросить persist.debug.oculus.* — нужен root (su).")
                        rc = 1
                    } else {
                        rc = 0
                    }
                } else {
                    rc = 0
                }
                if rc == 0 {
                    let out = sh("pm enable --user 0 com.oculus.updater")
                    for l in lines(out) where !l.trimmingCharacters(in: .whitespaces).isEmpty {
                        ui("    " + l.trimmingCharacters(in: .whitespaces))
                    }
                    ui("[UI] Обновления ОС снова разрешены.")
                }
            }
            DispatchQueue.main.async {
                self.appendLog(String(repeating: "=", count: 66))
                self.appendLog(rc == 0 ? "[UI] Операция с обновлениями ОС завершена."
                                       : "[UI] Операция с обновлениями ОС завершилась ошибкой.")
                self.setBusy(false)
                self.refreshNow()
            }
        }
    }

    // MARK: - обновление приложения на шлеме и проверка обновлений (GitHub Release)

    private static func pickAsset(_ assets: [String: String], suffix: String, contains: String = "") -> String? {
        for (name, url) in assets {
            let ln = name.lowercased()
            if ln.hasSuffix(suffix.lowercased()) && ln.contains(contains.lowercased()) {
                return url
            }
        }
        return nil
    }

    private func fetchLatestRelease(completion: @escaping (String?, [String: String], String) -> Void) {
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
                      let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    completion(nil, [:], AppConst.releasesPage)
                    return
                }
                let tag = (obj["tag_name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                var assets: [String: String] = [:]
                if let arr = obj["assets"] as? [[String: Any]] {
                    for a in arr {
                        if let name = a["name"] as? String, !name.isEmpty,
                           let u = a["browser_download_url"] as? String {
                            assets[name] = u
                        }
                    }
                }
                let html = (obj["html_url"] as? String) ?? AppConst.releasesPage
                if !tag.isEmpty {
                    let changed = tag != self.relTag
                    self.relTag = tag
                    self.relVer = parseVer(tag)
                    self.relAssets = assets
                    self.relHTML = html
                    if let apk = AppModel.pickAsset(assets, suffix: ".apk") {
                        self.relURL = apk
                    }
                    if changed {
                        self.releaseTag = tag
                        if self.lastLoggedTag != tag {
                            self.lastLoggedTag = tag
                            self.appendLog("[UI] GitHub: последний релиз \(tag)")
                        }
                    }
                }
                completion(tag.isEmpty ? nil : tag, assets, html)
            }
        }.resume()
    }

    private func refreshRelease() {
        if relLoading { return }
        fetchLatestRelease { _, _, _ in }
    }

    /// Проверка обновлений самого приложения (кнопка «Проверить обновления» и авто при запуске).
    func checkForAppUpdate(manual: Bool = false) {
        if updateCheckRunning { return }
        updateCheckRunning = true
        if manual {
            appendLog("[UI] Проверяю обновления на GitHub…")
        }
        fetchLatestRelease { [weak self] tag, assets, html in
            guard let self = self else { return }
            self.updateCheckRunning = false
            guard let tag = tag else {
                if manual {
                    self.appendLog("[UI] Не удалось проверить обновления (GitHub недоступен).")
                    self.updateDialog = .message(title: "Обновление",
                                                 text: "Не удалось проверить обновления.\nПроверьте подключение к интернету.")
                }
                return
            }
            if verLess(parseVer(AppConst.version), parseVer(tag)) {
                if manual || self.promptedTag != tag {
                    self.promptedTag = tag
                    let zip = AppModel.pickAsset(assets, suffix: ".zip", contains: "macos")
                    self.updateDialog = .available(tag: tag, assetURL: zip, htmlURL: html)
                }
            } else if manual {
                self.appendLog("[UI] Установлена последняя версия: v\(AppConst.version)")
                self.updateDialog = .message(title: "Обновление",
                                             text: "У вас установлена последняя версия: v\(AppConst.version).")
            }
        }
    }

    func dismissUpdateDialog() {
        updateDialog = nil
    }

    func openReleasePage() {
        var html = AppConst.releasesPage
        if case let .available(_, _, h)? = updateDialog { html = h }
        if let u = URL(string: html) { NSWorkspace.shared.open(u) }
    }

    func downloadAppUpdate() {
        guard case let .available(tag, assetURL, _)? = updateDialog, !updateDownloading else { return }
        guard let urlStr = assetURL, let url = URL(string: urlStr) else {
            openReleasePage()
            return
        }
        updateDownloading = true
        appendLog("[UI] Скачиваю \(tag) с GitHub…")
        let filename = url.lastPathComponent
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self = self else { return }
            let fm = FileManager.default
            let dst: URL
            if let dl = fm.urls(for: .downloadsDirectory, in: .userDomainMask).first {
                dst = dl.appendingPathComponent(filename)
            } else {
                dst = fm.temporaryDirectory.appendingPathComponent(filename)
            }
            var req = URLRequest(url: url, timeoutInterval: 600)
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
                    if fm.fileExists(atPath: dst.path) { try fm.removeItem(at: dst) }
                    do { try fm.moveItem(at: loc, to: dst) } catch { try fm.copyItem(at: loc, to: dst) }
                } catch { dlError = error }
            }.resume()
            sem.wait()
            DispatchQueue.main.async {
                self.updateDownloading = false
                if let e = dlError {
                    self.appendLog("[UI] Не удалось скачать обновление: \(e.localizedDescription)")
                    self.updateDialog = .message(title: "Обновление",
                                                 text: "Не удалось скачать обновление:\n\(e.localizedDescription)")
                } else {
                    let size = (try? fm.attributesOfItem(atPath: dst.path)[.size] as? NSNumber)?.intValue ?? 0
                    self.appendLog("[UI] Скачано: \(dst.path) (\(size) байт).")
                    NSWorkspace.shared.activateFileViewerSelecting([dst])
                    self.updateDialog = .message(title: "Обновление",
                                                 text: "Файл скачан:\n\(dst.path)\n\nРаспакуйте и запустите новую версию.")
                }
            }
        }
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
