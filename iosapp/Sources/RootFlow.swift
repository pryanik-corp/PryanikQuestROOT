import Foundation
import CryptoKit

/// Цепочка получения root по Wi-Fi ADB (порт root.ps1 / RootFlow.java):
/// проверка версии → payload → проба KASLR → эксплойт → проверка root.
final class RootFlow {
    private let client: AdbClient
    private let payloadDir: URL
    private let log: (String) -> Void

    init(client: AdbClient, payloadDir: URL, log: @escaping (String) -> Void) {
        self.client = client
        self.payloadDir = payloadDir
        self.log = log
    }

    private func step(_ m: String) { log("[*] " + m) }
    private func info(_ m: String) { log("    " + m) }

    private func sh(_ cmd: String, timeout: TimeInterval = 30) throws -> String {
        let r = try client.shell(cmd, timeout: timeout)
        return r.stdout
    }

    private func sha256Hex(_ url: URL) -> String? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private func hex(_ v: UInt64) -> String { String(v, radix: 16) }

    func run() -> Int32 {
        do {
            return try runInner()
        } catch {
            return fail(error.localizedDescription)
        }
    }

    private func fail(_ m: String) -> Int32 {
        log("")
        log("[ОШИБКА] " + m)
        return 1
    }

    private func runInner() throws -> Int32 {
        log("============================================================")
        log("  PryanikQuestROOT - root для Meta Quest 3S (panther)")
        log("  Wi-Fi ADB · build \(AppConst.deviceBuild) / kernel \(AppConst.deviceKernel)")
        log("============================================================")
        log("")

        // ------------------------------------------------------------ precheck
        step("Читаю свойства шлема и проверяю версию...")
        let preCmd = #"""
echo BOOT_ID=$(cat /proc/sys/kernel/random/boot_id)
echo DEVICE=$(getprop ro.product.device)
echo KERNEL=$(uname -r)
echo BUILD=$(getprop ro.build.version.incremental)
echo SHELL_ID=$(id)
echo ENFORCE=$(getenforce)
echo ENFORCE_RAW=$(cat /sys/fs/selinux/enforce)
echo SU_ID=$(timeout 10 su -c id 2>/dev/null)
echo PREV_BOOT=$(head -n 1 /data/local/tmp/buffter_exploit.log 2>/dev/null)
echo APP_BOOT_MARKER=$(cat /data/local/tmp/buffter_app_boot_marker 2>/dev/null)
echo PROCS_BEGIN
ps -A -o pid,args
echo PROCS_END
"""#
        let pre = try sh(preCmd, timeout: 45)
        if pre.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw AdbError.flow("Не удалось прочитать свойства шлема через ADB.")
        }

        let bootId = marked(pre, "BOOT_ID")
        if !hasMatch("^[0-9a-fA-F-]{8,64}$", bootId) {
            throw AdbError.flow("Не удалось прочитать boot id шлема (значение: '\(bootId)').")
        }

        let device = marked(pre, "DEVICE")
        let kernel = marked(pre, "KERNEL")
        let build = marked(pre, "BUILD")
        info("Модель: \(device) | Ядро: \(kernel) | Сборка: \(build) | Boot: \(bootId)")

        if device != AppConst.deviceName {
            throw AdbError.flow("Root поддерживается ТОЛЬКО для Meta Quest 3S (panther). Это устройство сообщает: '\(device)'. Остановлено.")
        }
        if kernel != AppConst.deviceKernel {
            throw AdbError.flow("Root поддерживается ТОЛЬКО для ядра \(AppConst.deviceKernel). Шлем сообщает: '\(kernel)'. Остановлено.")
        }
        if build != AppConst.deviceBuild {
            throw AdbError.flow("Root поддерживается ТОЛЬКО для сборки \(AppConst.deviceBuild). Шлем сообщает: '\(build)'. Остановлено.")
        }
        info("Версия подходит: Meta Quest 3S, нужные сборка и ядро.")

        let shellIdText = marked(pre, "SHELL_ID")
        let suId = marked(pre, "SU_ID")
        if shellIdText.contains("uid=0") || suId.contains("uid=0") {
            log("")
            log("[=] Root уже активен на этой загрузке.")
            info(suId.isEmpty ? shellIdText : suId)
            return 0
        }

        let appMarker = marked(pre, "APP_BOOT_MARKER")
        if appMarker == bootId {
            throw AdbError.flow("На этой загрузке эксплойт уже запускался (boot marker). Перезагрузите шлем и повторите.")
        }
        let prevBoot = marked(pre, "PREV_BOOT")
        if prevBoot.contains("BOOT_ID actual=\(bootId)") {
            throw AdbError.flow("На этой загрузке эксплойт уже запускался (по логу buffter_exploit.log). Перезагрузите шлем и повторите.")
        }

        let enforce = marked(pre, "ENFORCE")
        let enforceRaw = marked(pre, "ENFORCE_RAW")
        if enforce != "Enforcing" || enforceRaw != "1" {
            throw AdbError.flow("SELinux перед запуском: \(enforce) (raw=\(enforceRaw)). Нужно свежее состояние Enforcing — перезагрузите шлем и повторите.")
        }

        if let pm = firstMatch("(?s)PROCS_BEGIN\\r?\\n(.*?)\\r?\\n?PROCS_END", normalize(pre)) {
            let busy = lines(pm[1]).filter { $0.contains("wq7x_run") || $0.contains("wq7x_kprobe") }
            if !busy.isEmpty {
                throw AdbError.flow("Уже работает другой процесс эксплойта: \(busy.joined(separator: "; ")). Дождитесь окончания или перезагрузите шлем.")
            }
        }

        // ------------------------------------------------------------ payload
        var isDir: ObjCBool = false
        if !FileManager.default.fileExists(atPath: payloadDir.path, isDirectory: &isDir) || !isDir.boolValue {
            throw AdbError.flow("Не найдена папка payload в приложении: \(payloadDir.path)")
        }

        step("Проверяю целостность payload (SHA-256)...")
        for a in AppConst.assetNames {
            let f = payloadDir.appendingPathComponent(a)
            if !FileManager.default.fileExists(atPath: f.path) {
                throw AdbError.flow("В папке payload отсутствует файл: \(a)")
            }
            guard let h = sha256Hex(f) else {
                throw AdbError.flow("Не удалось прочитать файл payload: \(a)")
            }
            if h != AppConst.expectedHashes[a] {
                throw AdbError.flow("Хэш файла payload не совпадает: \(a) (получен \(h))")
            }
        }
        info("Все 13 файлов на месте, хэши совпадают.")

        step("Копирую payload в /data/local/tmp...")
        for a in AppConst.assetNames {
            let local = payloadDir.appendingPathComponent(a)
            guard let data = try? Data(contentsOf: local) else {
                throw AdbError.flow("Не удалось прочитать payload/\(a)")
            }
            let dn = deviceFileName(a)
            do {
                try client.pushData(data, remotePath: "/data/local/tmp/" + dn)
            } catch {
                throw AdbError.flow("adb push не удался для \(a): \(error.localizedDescription)")
            }
        }

        let stageCmd = #"""
cd /data/local/tmp || exit 1
mkdir -p rb 2>/dev/null
chmod 0777 /data/local/tmp /data/local/tmp/rb 2>/dev/null
chmod 755 wq7x_run wq7x_kprobe cranberry_payload.sh session.sh singularity_magisk.sh guard.sh asuid submount fixdir rb_daemon rb_su
chmod 644 librootbeer_su.so singularity-Magisk.apk
rm -f buffter_exploit.log buffter_kaslr.log test_payload_result session.log rootbeer_payload_result rootbeer_result rootbeer_daemon.log rootbeer_guard.log
: > session.log
: > rootbeer_payload_result
: > rootbeer_result
: > rootbeer_daemon.log
: > rootbeer_guard.log
chmod 0666 session.log rootbeer_payload_result rootbeer_result rootbeer_daemon.log rootbeer_guard.log
sha256sum wq7x_run wq7x_kprobe cranberry_payload.sh session.sh singularity_magisk.sh guard.sh librootbeer_su.so singularity-Magisk.apk asuid submount fixdir rb_daemon rb_su
echo STAGE_DONE
"""#
        let st = try sh(stageCmd, timeout: 90)
        if !st.contains("STAGE_DONE") {
            throw AdbError.flow("Не удалось подготовить файлы на шлеме: \(st)")
        }
        var got: [String: String] = [:]
        for ln in lines(st) {
            let t = ln.trimmingCharacters(in: .whitespaces)
            if let mm = firstMatch("^([0-9a-fA-F]{64})\\s+(\\S+)$", t) {
                got[mm[2]] = mm[1].lowercased()
            }
        }
        for a in AppConst.assetNames {
            let dn = deviceFileName(a)
            if got[dn] == nil {
                let one = try sh("sha256sum /data/local/tmp/\(dn)", timeout: 20)
                if let mm = firstMatch("^([0-9a-fA-F]{64})\\s+(\\S+)$", one.trimmingCharacters(in: .whitespacesAndNewlines)) {
                    got[dn] = mm[1].lowercased()
                }
            }
            guard let h = got[dn] else {
                throw AdbError.flow("На шлеме не найден файл \(dn)")
            }
            if h != AppConst.expectedHashes[a] {
                throw AdbError.flow("Хэш на шлеме не совпал: \(dn)")
            }
        }
        info("Файлы подготовлены, SHA-256 на шлеме совпадают.")

        var markerCmd = #"""
printf '%s\n' '__BOOTID__' > /data/local/tmp/buffter_app_boot_marker || exit 1
test "$(cat /data/local/tmp/buffter_app_boot_marker)" = '__BOOTID__' || exit 1
echo BOOT_MARKER_SET
"""#
        markerCmd = markerCmd.replacingOccurrences(of: "__BOOTID__", with: bootId)
        let mk = try sh(markerCmd, timeout: 20)
        if !mk.contains("BOOT_MARKER_SET") {
            throw AdbError.flow("Не удалось записать boot-marker: \(mk)")
        }

        // ------------------------------------------------------------ KASLR probe
        step("Проба KASLR (wq7x_kprobe)...")
        let probeCmd = #"""
echo PROBE_START=$(date '+%m-%d %H:%M:%S')
cd /data/local/tmp || exit 1
timeout -k 2 30 ./wq7x_kprobe >buffter_kaslr.log 2>&1
echo FILTERPROBE_RC=$?
echo ===KERNEL_TAIL===
logcat -b kernel -d -t 512
"""#
        var probeOut = ""
        var probeRc = ""
        for probeTry in 1...3 {
            probeOut = try sh(probeCmd, timeout: 60)
            probeRc = marked(probeOut, "FILTERPROBE_RC")
            if probeRc == "0" { break }
            info("Проба не удалась (код \(probeRc)), повтор \(probeTry) из 3...")
            if probeTry < 3 { Thread.sleep(forTimeInterval: 2) }
        }
        if probeRc != "0" {
            throw AdbError.flow("wq7x_kprobe завершился с кодом \(probeRc). Перезагрузите шлем и повторите.")
        }
        let probeStart = marked(probeOut, "PROBE_START")
        if probeStart.isEmpty {
            throw AdbError.flow("Не удалось получить время старта пробы. Перезагрузите шлем и повторите.")
        }

        let kernelTail: String
        if let r = probeOut.range(of: "===KERNEL_TAIL===") {
            kernelTail = normalize(String(probeOut[r.upperBound...]))
        } else {
            kernelTail = normalize(probeOut)
        }

        guard let warn = filterWarn(kernelTail) else {
            throw AdbError.flow("Проба не дала свежего WARNING process_preds+0x6c8 с Comm: wq7x_kprobe. Перезагрузите шлем и повторите.")
        }
        if warn.stamp < probeStart {
            throw AdbError.flow("Найден устаревший WARN (\(warn.stamp)), новее старта пробы (\(probeStart)) нет. Перезагрузите шлем и повторите.")
        }
        let slideResult = computeSlide(x28: warn.x28)
        if let err = slideResult.error { throw AdbError.flow(err) }
        let slideHex = slideResult.hex
        info("WARN \(warn.stamp), x28=\(hex(warn.x28)), slide=\(slideHex)")

        // ------------------------------------------------------------ exploit
        step("Запускаю эксплойт (одна попытка на эту загрузку)...")
        var exploitCmd = #"""
cd /data/local/tmp || exit 1
rm -f buffter_exploit.log
setsid sh -c './wq7x_run 16000 600 100 30000 200 20000 5000 100000 200 1 auto auto 1 1 64 1 5 __SLIDE__ >buffter_exploit.log 2>&1; echo EXPLOIT_RC=$? >>buffter_exploit.log' >/dev/null 2>&1 </dev/null &
echo EXPLOIT_STARTED=$!
"""#
        exploitCmd = exploitCmd.replacingOccurrences(of: "__SLIDE__", with: slideHex)
        let startOut = try sh(exploitCmd, timeout: 20)
        if !startOut.contains("EXPLOIT_STARTED=") {
            throw AdbError.flow("Не удалось запустить эксплойт: \(startOut)")
        }

        info("Эксплойт запущен. Ждём завершения (до 15 минут, не отключайте шлем и не блокируйте экран)...")
        let deadline = Date().addingTimeInterval(900)
        var exploitLog = ""
        var finished = false
        while Date() < deadline {
            Thread.sleep(forTimeInterval: 2)
            exploitLog = normalize(try sh("cat /data/local/tmp/buffter_exploit.log 2>/dev/null", timeout: 15))
            if exploitLog.contains("BUFFTER_PAYLOAD_DONE") || exploitLog.contains("EXPLOIT_RC=") {
                finished = true
                break
            }
        }
        if !finished {
            throw AdbError.flow("Эксплойт не завершился за 15 минут. Последние строки лога:\n" + tailText(exploitLog, 12) + "\nПерезагрузите шлем и повторите.")
        }
        if !exploitLog.contains("BUFFTER_PAYLOAD_DONE rc=0") {
            throw AdbError.flow("Эксплойт завершился без успешного маркера BUFFTER_PAYLOAD_DONE rc=0. Хвост лога:\n" + tailText(exploitLog, 15) + "\nПерезагрузите шлем и повторите.")
        }
        if !exploitLog.contains("SESSION_RC=0") {
            throw AdbError.flow("В логе эксплойта нет SESSION_RC=0. Перезагрузите шлем и повторите.")
        }
        if !exploitLog.contains("STAGE1_LEAK") || !exploitLog.contains("STAGE2_FINAL_ARMED") {
            throw AdbError.flow("В логе эксплойта нет маркеров STAGE1_LEAK / STAGE2_FINAL_ARMED. Перезагрузите шлем и повторите.")
        }
        let slideRegex = "(?m)^KASLR slide=(?:0x)?" + escaped(slideHex) + "(\\s|$)"
        if !hasMatch(slideRegex, exploitLog) {
            throw AdbError.flow("Эксплойт не использовал вычисленный slide \(slideHex). Перезагрузите шлем и повторите.")
        }
        if !hasMatch("CapEff:\\s*000001ffffffffff", exploitLog) {
            throw AdbError.flow("Лог эксплойта не показывает полный набор capabilities (CapEff=000001ffffffffff).")
        }
        if !hasMatch("(?m)^BRIDGE_ENFORCE_RAW=0\\s*$", exploitLog) {
            throw AdbError.flow("Лог эксплойта не показывает SELinux enforce=0.")
        }
        if !hasMatch("(?m)^BRIDGE_GETENFORCE_AFTER=Permissive\\s*$", exploitLog) {
            throw AdbError.flow("Лог эксплойта не показывает SELinux Permissive после сессии.")
        }

        let proofRe = "^(BOOT_ID|KASLR_LOGCAT|KASLR slide=|STAGE1_HIT|STAGE1_LEAK|STAGE2_PREP_HIT|STAGE2_FINAL_ARMED|STAGE2_FINAL_HIT|ROOT_RESULT|===== buffter payload bridge =====|BUFFTER_PAYLOAD_START|BRIDGE_PID=|uid=0\\(root\\)|CapEff:|BRIDGE_ENFORCE_RAW=|BRIDGE_GETENFORCE=|BRIDGE_CONTEXT=|SESSION_RC=|BRIDGE_ENFORCE_AFTER_RAW=|BRIDGE_GETENFORCE_AFTER=|BUFFTER_PAYLOAD_DONE|EXPLOIT_RC=)"
        log("    --- ключевые строки лога эксплойта ---")
        for ln in lines(exploitLog) {
            let t = ln.replacingOccurrences(of: "\\s+$", with: "", options: .regularExpression)
            if hasMatch(proofRe, t) {
                info(t)
            }
        }

        // ------------------------------------------------------------ verify
        step("Проверяю root...")
        let verifyCmd = #"""
echo BOOT_ID=$(cat /proc/sys/kernel/random/boot_id)
echo ENFORCE=$(getenforce)
echo ENFORCE_RAW=$(cat /sys/fs/selinux/enforce)
echo MAGISKD=$(pidof magiskd)
ls -l /system/bin/su /system/bin/magisk 2>/dev/null
cat /data/local/tmp/rootbeer_result 2>/dev/null
"""#
        let ver = try sh(verifyCmd, timeout: 20)
        if marked(ver, "BOOT_ID") != bootId {
            throw AdbError.flow("Шлем перезагрузился во время выполнения. Запустите скрипт заново.")
        }
        let vEnforce = marked(ver, "ENFORCE")
        let vEnforceRaw = marked(ver, "ENFORCE_RAW")
        if vEnforce != "Permissive" || vEnforceRaw != "0" {
            throw AdbError.flow("SELinux после эксплойта: \(vEnforce) (raw=\(vEnforceRaw)), ожидалось Permissive/0.")
        }
        if !ver.contains("ROOTBEER_RESULT=1") {
            throw AdbError.flow("В /data/local/tmp/rootbeer_result нет ROOTBEER_RESULT=1.")
        }
        let magiskd = marked(ver, "MAGISKD")
        if magiskd.isEmpty {
            throw AdbError.flow("Процесс magiskd не запущен.")
        }
        let suOut = try sh("su -c id", timeout: 20)
        if !suOut.contains("uid=0") {
            throw AdbError.flow("su -c id не вернул uid=0: \(suOut)")
        }
        let grantOut = (try? sh("pm grant \(AppConst.appPkg) android.permission.WRITE_SECURE_SETTINGS", timeout: 20)) ?? ""
        if grantOut.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            info("Право WRITE_SECURE_SETTINGS выдано приложению PryanikQuestROOT (если оно установлено).")
        } else {
            info("pm grant: \(grantOut.trimmingCharacters(in: .whitespacesAndNewlines))")
        }

        log("")
        log("============================================================")
        log("  ROOT ПОЛУЧЕН!")
        log("============================================================")
        info(suOut.trimmingCharacters(in: .whitespacesAndNewlines))
        info("magiskd pid: \(magiskd), SELinux: \(vEnforce)")
        log("")
        log("Root рантаймовый: разделы не изменяются, после перезагрузки шлема root пропадёт.")
        log("На этой загрузке повторный запуск невозможен (одна попытка на boot).")
                log("Индикаторы шлема мигают зелёным 10 секунд, затем горят зелёным 15 секунд и гаснут.")
        return 0
    }
}
