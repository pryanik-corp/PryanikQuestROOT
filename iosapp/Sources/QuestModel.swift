import Foundation
import Combine
#if os(iOS)
import UIKit
#endif

struct UpdateAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    let isUpdate: Bool
    let url: URL?
}

final class QuestModel: ObservableObject {
    // Прямое подключение (plain TCP, порт 5555).
    @Published var host: String = UserDefaults.standard.string(forKey: "pq_host") ?? "192.168.1.50"
    @Published var port: String = UserDefaults.standard.string(forKey: "pq_port") ?? "5555"
    // Сопряжение по коду (Wireless debugging pairing).
    @Published var pairingCode: String = ""
    @Published var pairingPort: String = UserDefaults.standard.string(forKey: "pq_pairing_port") ?? ""
    @Published var pairingService: AdbMdnsService?
    @Published var connectService: AdbMdnsService?
    @Published var paired: Bool = UserDefaults.standard.bool(forKey: "pq_paired")
    @Published var secureConnected: Bool = false
    @Published var discoveryStarted: Bool = false

    @Published var connected: Bool = false
    @Published var busy: Bool = false {
        didSet {
            #if os(iOS)
            DispatchQueue.main.async { UIApplication.shared.isIdleTimerDisabled = self.busy }
            #endif
        }
    }
    @Published var info: [String: String] = [:]
    @Published var logs: [String] = []
    @Published var updateAlert: UpdateAlert? = nil

    private var client: AdbClient?
    private let queue = DispatchQueue(label: "com.pryanik.questroot.io")
    private let pairingBrowser = AdbServiceBrowser(type: AdbServiceBrowser.pairingType)
    private let connectBrowser = AdbServiceBrowser(type: AdbServiceBrowser.connectType)
    private var appUpdateRunning = false
    private var lastAppUpdateAttempt: (tag: String, at: Date)? = nil
    private var updateCheckRunning = false
    private var lastUpdatePromptTag: String? = nil

    /// Обновления ОС шлема заблокированы (persist.debug.oculus.* или com.oculus.updater отключён).
    var otaBlocked: Bool {
        let dis = (info["OTA_DISABLE"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let act = (info["OTA_ACTIVE"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let pkg = info["OTA_PKG"] ?? ""
        return dis == "1" || act == "true" || pkg.contains("com.oculus.updater")
    }

    init() {
        pairingBrowser.onChange = { [weak self] list in
            guard let self = self else { return }
            self.pairingService = list.first
            if let svc = list.first {
                let p = String(svc.port)
                if self.pairingPort != p {
                    self.pairingPort = p
                    UserDefaults.standard.set(p, forKey: "pq_pairing_port")
                }
            }
        }
        connectBrowser.onChange = { [weak self] list in
            self?.connectService = list.first
        }
        if let code = UserDefaults.standard.string(forKey: "pq_pair_code") {
            pairingCode = String(code.filter { $0.isNumber }.prefix(6))
        }
        startDiscovery()

        // Автопроверка обновлений приложения на GitHub (версия + ссылка на релиз).
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.checkAppUpdate(manual: false)
        }

        // Отладочный автозапуск подключения (аргумент запуска -pq_autoconnect 1).
        if UserDefaults.standard.bool(forKey: "pq_autoconnect") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.connect()
            }
        }
        // Отладочный автозапуск сопряжения по коду (-pq_autopair 1 -pq_pair_code 123456).
        if UserDefaults.standard.bool(forKey: "pq_autopair") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
                self?.pairAndConnect()
            }
        }
    }

    static var payloadDir: URL {
        (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appendingPathComponent("payload")
    }

    /// Перезапуск поиска шлема в локальной сети (Bonjour: pairing и connect порты).
    func startDiscovery() {
        discoveryStarted = true
        pairingBrowser.start()
        connectBrowser.start()
    }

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
        #if os(iOS)
        UIPasteboard.general.string = logs.joined(separator: "\n")
        #endif
    }

    // MARK: - подключение

    private func trimmedHost() -> String {
        host.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func pairingTarget() -> (host: String, port: UInt16) {
        if let svc = pairingBrowser.latest {
            return (svc.host, svc.port)
        }
        let h = trimmedHost()
        let p = UInt16(pairingPort.trimmingCharacters(in: .whitespacesAndNewlines))
        return (h, p ?? 0)
    }

    /// Сопряжение по 6-значному коду с последующим защищённым подключением (STLS/TLS 1.3).
    func pairAndConnect() {
        guard !busy else { return }
        let code = pairingCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard code.count == 6, code.allSatisfy({ $0 >= "0" && $0 <= "9" }) else {
            appendLog("[UI] Введите 6 цифр кода сопряжения с экрана шлема.")
            return
        }
        let target = pairingTarget()
        guard !target.host.isEmpty, target.port != 0 else {
            appendLog("[UI] Порт сопряжения не найден. На шлеме откройте «Беспроводная отладка» → «Сопряжение по коду» и подождите 2–3 секунды (или впишите IP шлема и порт сопряжения вручную).")
            return
        }
        let targetHost = target.host
        let targetPort = target.port
        UserDefaults.standard.set(String(targetPort), forKey: "pq_pairing_port")

        busy = true
        connected = false
        info = [:]
        appendLog("[UI] Сопряжение с \(targetHost):\(targetPort) по коду \(code)…")
        appendLog("[UI] Открыт TLS 1.3 → SPAKE2 → обмен ключами (до 25 с). Подтвердите код на шлеме, если появится запрос.")

        queue.async { [weak self] in
            guard let self = self else { return }
            do {
                let guid = try WadbPairing.pair(host: targetHost, port: targetPort, code: code) { line in
                    self.appendLog("[PAIR] " + line)
                }
                DispatchQueue.main.async {
                    self.paired = true
                    self.pairingCode = ""
                    UserDefaults.standard.set(true, forKey: "pq_paired")
                    self.appendLog("[UI] Шлем сопряжён (GUID \(guid)). Ищу порт защищённого подключения…")
                }

                // Ждём _adb-tls-connect._tcp (до 10 с) — порт может появиться/обновиться после сопряжения.
                var svc = self.connectBrowser.latest
                let deadline = Date().addingTimeInterval(10)
                while svc == nil && Date() < deadline {
                    Thread.sleep(forTimeInterval: 0.25)
                    svc = self.connectBrowser.latest
                }
                guard let cs = svc else {
                    throw AdbError.connection("Сопряжение прошло (GUID \(guid)), но порт _adb-tls-connect._tcp не найден. Оставьте открытым экран «Беспроводная отладка» и нажмите «Подключиться».")
                }
                try self.openSecureAndCollect(host: cs.host, port: cs.port) { h, p in
                    self.appendLog("[UI] Защищённое подключение (TLS 1.3) к \(h):\(p)…")
                }
            } catch {
                DispatchQueue.main.async {
                    self.connected = false
                    self.secureConnected = false
                    self.client?.close()
                    self.client = nil
                    self.busy = false
                    self.appendLog("[UI] Ошибка сопряжения: \(error.localizedDescription)")
                }
            }
        }
    }

    /// Подключение: если найден _adb-tls-connect._tcp — по TLS (после сопряжения по коду),
    /// иначе — прямое plain-TCP подключение на указанный IP:порт (5555).
    func connect() {
        guard !busy else { return }
        if let cs = connectBrowser.latest {
            let h = cs.host
            let p = cs.port
            busy = true
            connected = false
            info = [:]
            appendLog("[UI] Найден порт защищённого подключения \(h):\(p). Подключаюсь по TLS 1.3…")
            queue.async { [weak self] in
                guard let self = self else { return }
                do {
                    try self.openSecureAndCollect(host: h, port: p) { hh, pp in
                        self.appendLog("[UI] Защищённое подключение (TLS 1.3) к \(hh):\(pp)…")
                    }
                } catch {
                    DispatchQueue.main.async {
                        self.connected = false
                        self.secureConnected = false
                        self.client?.close()
                        self.client = nil
                        self.busy = false
                        self.appendLog("[UI] Ошибка подключения: \(error.localizedDescription)")
                    }
                }
            }
            return
        }
        let h = trimmedHost()
        let p = UInt16(port.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 5555
        guard !h.isEmpty else {
            appendLog("[UI] Введите IP шлема.")
            return
        }
        UserDefaults.standard.set(h, forKey: "pq_host")
        UserDefaults.standard.set(String(p), forKey: "pq_port")

        busy = true
        connected = false
        info = [:]
        appendLog("[UI] Подключаюсь к \(h):\(p) по Wi-Fi ADB (без TLS)…")

        queue.async { [weak self] in
            guard let self = self else { return }
            let c = AdbClient(host: h, port: p)
            do {
                try c.open { line in self.appendLog("[ADB] " + line) }
                let info = try self.collectInfo(c)
                self.client = c
                DispatchQueue.main.async {
                    self.info = info
                    self.connected = true
                    self.secureConnected = false
                    self.busy = false
                    self.appendLog("[UI] Подключено: \(h):\(p)")
                    // Отладочный автозапуск root (аргумент запуска -pq_autoroot 1).
                    if UserDefaults.standard.bool(forKey: "pq_autoroot") {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                            self?.startRoot()
                        }
                    } else {
                        self.maybeUpdateApp()
                    }
                }
            } catch {
                c.close()
                self.client = nil
                DispatchQueue.main.async {
                    self.connected = false
                    self.secureConnected = false
                    self.busy = false
                    self.appendLog("[UI] Ошибка подключения: \(error.localizedDescription)")
                }
            }
        }
    }

    /// Открывает TLS-сессию (STLS) и собирает свойства устройства. Вызывается из фоновой очереди.
    private func openSecureAndCollect(host h: String, port p: UInt16, intro: (String, UInt16) -> Void) throws {
        intro(h, p)
        let c = AdbClient(host: h, port: p)
        do {
            try c.openSecure { line in self.appendLog("[ADB] " + line) }
            let info = try self.collectInfo(c)
            self.client = c
            DispatchQueue.main.async {
                self.info = info
                self.connected = true
                self.secureConnected = true
                self.busy = false
                self.appendLog("[UI] Подключено (TLS): \(h):\(p)")
                if UserDefaults.standard.bool(forKey: "pq_autoroot") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                        self?.startRoot()
                    }
                } else {
                    self.maybeUpdateApp()
                }
            }
        } catch {
            c.close()
            throw error
        }
    }

    func disconnect() {
        guard !busy else { return }
        queue.async { [weak self] in
            self?.client?.close()
            self?.client = nil
            DispatchQueue.main.async {
                self?.connected = false
                self?.secureConnected = false
                self?.info = [:]
                self?.appendLog("[UI] Отключено.")
            }
        }
    }

    func refresh() {
        guard !busy, connected else { return }
        busy = true
        queue.async { [weak self] in
            guard let self = self, let c = self.client else {
                DispatchQueue.main.async { self?.busy = false }
                return
            }
            do {
                let info = try self.collectInfo(c)
                DispatchQueue.main.async {
                    self.info = info
                    self.busy = false
                }
            } catch {
                DispatchQueue.main.async {
                    self.busy = false
                    self.appendLog("[UI] Не удалось обновить состояние: \(error.localizedDescription)")
                }
            }
        }
    }

    // MARK: - блокировка/возврат обновлений ОС шлема

    func toggleOTAUpdates() {
        guard !busy, connected, let c = client else {
            appendLog("[UI] Шлем не подключён — блокировка обновлений недоступна.")
            return
        }
        let blocked = otaBlocked
        busy = true
        appendLog(String(repeating: "=", count: 60))
        appendLog(blocked ? "[UI] Возвращаю обновления ОС…" : "[UI] Блокирую обновления ОС…")
        queue.async { [weak self] in
            guard let self = self else { return }
            func sh(_ cmd: String, _ timeout: TimeInterval = 20) -> String {
                (try? c.shell(cmd, timeout: timeout).stdout) ?? ""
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
            let newInfo = try? self.collectInfo(c)
            DispatchQueue.main.async {
                if let ni = newInfo { self.info = ni }
                self.appendLog(String(repeating: "=", count: 60))
                self.appendLog(rc == 0 ? "[UI] Операция с обновлениями ОС завершена."
                                       : "[UI] Операция с обновлениями ОС завершилась ошибкой.")
                self.busy = false
            }
        }
    }

    // MARK: - root

    func startRoot() {
        guard !busy, connected, let c = client else { return }
        busy = true
        appendLog(String(repeating: "=", count: 60))
        appendLog("[UI] Запуск root по Wi-Fi ADB…")
        queue.async { [weak self] in
            guard let self = self else { return }
            let flow = RootFlow(client: c, payloadDir: QuestModel.payloadDir) { line in
                DispatchQueue.main.async { self.appendLog(line) }
            }
            let rc = flow.run()
            let newInfo = try? self.collectInfo(c)
            DispatchQueue.main.async {
                self.appendLog(String(repeating: "=", count: 60))
                if rc == 0 {
                    self.appendLog("[UI] Готово: код 0.")
                } else {
                    self.appendLog("[UI] Процесс завершился с кодом \(rc).")
                }
                if let ni = newInfo { self.info = ni }
                self.busy = false
            }
        }
    }

    // MARK: - автоустановка/обновление APK PryanikQuestROOT на шлеме

    private struct ReleaseApk {
        let tag: String
        let version: [Int]
        let url: URL
        let html: URL
    }

    private func httpData(_ url: URL, timeout: TimeInterval = 60, acceptJSON: Bool = false) -> Data? {
        var req = URLRequest(url: url, timeoutInterval: timeout)
        req.setValue("PryanikQuestROOT-iOS", forHTTPHeaderField: "User-Agent")
        if acceptJSON {
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        }
        let sem = DispatchSemaphore(value: 0)
        var result: Data?
        URLSession.shared.dataTask(with: req) { data, _, _ in
            result = data
            sem.signal()
        }.resume()
        _ = sem.wait(timeout: .now() + timeout + 5)
        return result
    }

    private func fetchLatestReleaseApk() -> ReleaseApk? {
        guard let api = URL(string: "https://api.github.com/repos/\(AppConst.repo)/releases/latest"),
              let data = httpData(api, timeout: 20, acceptJSON: true),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = obj["tag_name"] as? String,
              let assets = obj["assets"] as? [[String: Any]] else {
            return nil
        }
        let htmlStr = (obj["html_url"] as? String) ?? AppConst.releasesPage
        let html = URL(string: htmlStr) ?? URL(string: AppConst.releasesPage)!
        for a in assets {
            guard let name = a["name"] as? String, name.lowercased().hasSuffix(".apk"),
                  let s = a["browser_download_url"] as? String,
                  let url = URL(string: s) else { continue }
            return ReleaseApk(tag: tag, version: parseVer(tag), url: url, html: html)
        }
        return nil
    }

    /// Проверка обновлений самого приложения. На iPhone вместо скачивания — переход на GitHub.
    func checkAppUpdate(manual: Bool = false) {
        guard !updateCheckRunning else { return }
        updateCheckRunning = true
        if manual { appendLog("[UI] Проверяю обновления на GitHub…") }
        queue.async { [weak self] in
            guard let self = self else { return }
            let rel = self.fetchLatestReleaseApk()
            DispatchQueue.main.async {
                self.updateCheckRunning = false
                guard let rel = rel else {
                    if manual {
                        self.appendLog("[UI] Не удалось проверить обновления (GitHub недоступен).")
                        self.updateAlert = UpdateAlert(title: "Обновление",
                                                       message: "Не удалось проверить обновления.\nПроверьте подключение к интернету.",
                                                       isUpdate: false, url: nil)
                    }
                    return
                }
                if verLess(parseVer(AppConst.version), rel.version) {
                    if manual || self.lastUpdatePromptTag != rel.tag {
                        self.lastUpdatePromptTag = rel.tag
                        self.updateAlert = UpdateAlert(
                            title: "Доступно обновление",
                            message: "Доступна версия \(rel.tag) (у вас v\(AppConst.version)). Открыть GitHub и скачать?",
                            isUpdate: true, url: rel.html)
                    }
                } else if manual {
                    self.appendLog("[UI] Установлена последняя версия: v\(AppConst.version)")
                    self.updateAlert = UpdateAlert(title: "Обновление",
                                                   message: "У вас установлена последняя версия: v\(AppConst.version).",
                                                   isUpdate: false, url: nil)
                }
            }
        }
    }

    func openReleasePage() {
        let url = updateAlert?.url ?? URL(string: AppConst.releasesPage)!
        #if os(iOS)
        UIApplication.shared.open(url)
        #endif
        updateAlert = nil
    }

    /// Проверяет установленный на шлеме APK и при необходимости ставит свежий из GitHub-релиза.
    func maybeUpdateApp() {
        guard !appUpdateRunning, connected, client != nil else { return }
        appUpdateRunning = true
        queue.async { [weak self] in
            guard let self = self else { return }
            defer { DispatchQueue.main.async { self.appUpdateRunning = false } }
            guard let c = self.client, self.connected else { return }

            var installed = ""
            if let r = try? c.shell("dumpsys package \(AppConst.appPkg) 2>/dev/null | grep -m1 versionName | cut -d= -f2", timeout: 15) {
                installed = r.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            guard let rel = self.fetchLatestReleaseApk() else {
                DispatchQueue.main.async {
                    self.appendLog("[UI] Не удалось проверить обновление PryanikQuestROOT.apk на GitHub.")
                }
                return
            }
            if !installed.isEmpty && !verLess(parseVer(installed), rel.version) {
                return
            }
            if let last = self.lastAppUpdateAttempt, last.tag == rel.tag,
               Date().timeIntervalSince(last.at) < 120 {
                return
            }
            self.lastAppUpdateAttempt = (rel.tag, Date())
            let was = installed.isEmpty ? "не установлено" : "v\(installed)"
            DispatchQueue.main.async {
                self.appendLog("[UI] PryanikQuestROOT на шлеме: \(was) — качаю \(rel.tag) с GitHub…")
            }
            guard let apk = self.httpData(rel.url, timeout: 120), apk.count > 100_000 else {
                DispatchQueue.main.async {
                    self.appendLog("[UI] Не удалось скачать APK \(rel.tag) с GitHub.")
                }
                return
            }
            DispatchQueue.main.async {
                self.appendLog("[UI] Скачано: PryanikQuestROOT-\(rel.tag).apk (\(apk.count) байт). Устанавливаю…")
            }
            do {
                let remote = "/data/local/tmp/PryanikQuestROOT.apk"
                try c.pushData(apk, remotePath: remote)
                let r = try c.shell("pm install -r \(remote)", timeout: 180)
                let out = (r.stdout + "\n" + r.stderr).trimmingCharacters(in: .whitespacesAndNewlines)
                let tail = out.components(separatedBy: "\n")
                    .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                    .suffix(2).joined(separator: " | ")
                DispatchQueue.main.async {
                    self.appendLog("[UI] Установка: \(tail.isEmpty ? "нет ответа" : tail)")
                }
                if out.contains("Success") {
                    _ = try? c.shell("pm grant \(AppConst.appPkg) android.permission.WRITE_SECURE_SETTINGS", timeout: 20)
                    _ = try? c.shell("rm -f \(remote)", timeout: 15)
                    DispatchQueue.main.async {
                        self.appendLog("[UI] PryanikQuestROOT \(rel.tag) установлен на шлем; WRITE_SECURE_SETTINGS выдан.")
                    }
                } else {
                    DispatchQueue.main.async {
                        self.appendLog("[UI] APK не установлен: \(tail)")
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    self.appendLog("[UI] Автообновление приложения не удалось: \(error.localizedDescription)")
                }
            }
        }
    }

    // MARK: - опрос устройства

    private func collectInfo(_ c: AdbClient) throws -> [String: String] {
        let cmd = [
            "echo BOOT_ID=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)",
            "echo MODEL=$(getprop ro.product.device 2>/dev/null)",
            "echo KERNEL=$(uname -r 2>/dev/null)",
            "echo BUILD=$(getprop ro.build.version.incremental 2>/dev/null)",
            "echo BATT=$(dumpsys battery 2>/dev/null | awk '/ level:/ {print $2}')",
            "echo ENFORCE=$(getenforce 2>/dev/null)",
            "echo ID=$(id)",
            "echo SU=$(timeout 5 su -c id 2>/dev/null | head -n 1)",
            "echo WLAN=$(ip -f inet addr show wlan0 2>/dev/null | awk '/inet / {print $2}')",
            "echo OTA_DISABLE=$(getprop persist.debug.oculus.disableota 2>/dev/null)",
            "echo OTA_ACTIVE=$(getprop persist.debug.oculus.disable_active_ota_override 2>/dev/null)",
            "echo OTA_PKG=$(pm list packages -d 2>/dev/null | grep com.oculus.updater | head -n 1)",
        ].joined(separator: "\n")
        let out = try c.shell(cmd, timeout: 20).stdout
        var info: [String: String] = [:]
        for raw in lines(out) {
            let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if let m = firstMatch("^([A-Z_]+)=(.*)$", t) {
                info[m[1]] = m[2].trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        if info["BOOT_ID"] == nil && info["MODEL"] == nil {
            throw AdbError.wire("Шлем не вернул свойства устройства")
        }
        return info
    }
}
