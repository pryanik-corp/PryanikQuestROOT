import Foundation

struct AdbResult {
    let output: String
    let exit: Int32
}

private final class DataBox {
    var data = Data()
}

enum Adb {
    /// Ищет adb: переменная окружения PQ_ADB → встроенный в бандл → стандартные места → PATH.
    static func locate() -> String {
        if let override = ProcessInfo.processInfo.environment["PQ_ADB"], !override.isEmpty {
            return override
        }
        var candidates: [String] = []
        if let res = Bundle.main.resourceURL {
            candidates.append(res.appendingPathComponent("adb").path)
        }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        candidates += [
            "/opt/homebrew/bin/adb",
            "/usr/local/bin/adb",
            home + "/Library/Android/sdk/platform-tools/adb",
            home + "/Android/Sdk/platform-tools/adb",
        ]
        for c in candidates where FileManager.default.isExecutableFile(atPath: c) {
            return c
        }
        if let path = ProcessInfo.processInfo.environment["PATH"] {
            for dir in path.split(separator: ":") {
                let p = "\(dir)/adb"
                if FileManager.default.isExecutableFile(atPath: p) { return p }
            }
        }
        return "adb"
    }

    /// Запускает adb, объединяя stdout и stderr, с таймаутом.
    static func run(_ adbPath: String, _ args: [String], timeout: Double = 30) -> AdbResult {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: adbPath)
        p.arguments = args
        var env = ProcessInfo.processInfo.environment
        let extra = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        env["PATH"] = ((env["PATH"] ?? "") + ":" + extra)
        p.environment = env
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        p.standardInput = FileHandle.nullDevice

        do {
            try p.run()
        } catch {
            return AdbResult(output: "adb: ошибка: \(error.localizedDescription)", exit: -1)
        }

        let box = DataBox()
        let sem = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .utility).async {
            box.data = pipe.fileHandleForReading.readDataToEndOfFile()
            sem.signal()
        }

        let deadline = Date().addingTimeInterval(timeout)
        while p.isRunning && Date() < deadline {
            usleep(20_000)
        }
        if p.isRunning {
            p.terminate()
            _ = sem.wait(timeout: .now() + 1.0)
            if p.isRunning { kill(p.processIdentifier, SIGKILL) }
            return AdbResult(output: decode(box.data) + "\nadb: таймаут \(Int(timeout)) с", exit: -2)
        }
        p.waitUntilExit()
        _ = sem.wait(timeout: .now() + 2.0)
        return AdbResult(output: decode(box.data), exit: p.terminationStatus)
    }

    static func decode(_ d: Data) -> String {
        if let s = String(data: d, encoding: .utf8) { return s }
        return String(decoding: d, as: UTF8.self)
    }
}

// ------------------------------------------------------------------ опрос состояния шлема (порт _collect_state из quest_ui.py)
struct QuestSnapshot {
    var status: String = "none"          // none | unauthorized | offline | device
    var info: [String: String] = [:]
    var serial: String = ""
    var usbSerial: String = ""
    var wifiSerial: String = ""
}

func isWifiSerial(_ s: String) -> Bool {
    // ip:port либо mDNS-имя беспроводной отладки (adb-<serial>-<id>._adb-tls-connect._tcp)
    s.contains(":") || s.contains("_adb-tls-connect") || s.hasSuffix("._tcp")
}

func collectState(adbPath: String) -> QuestSnapshot {
    let out = Adb.run(adbPath, ["devices"], timeout: 8).output
    var entries: [(String, String)] = []
    let outLines = lines(out)
    if outLines.count > 1 {
        for raw in outLines.dropFirst() {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }
            let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
            if parts.count >= 2 { entries.append((parts[0], parts[1])) }
        }
    }
    if entries.isEmpty { return QuestSnapshot(status: "none") }

    let devices = entries.filter { $0.1 == "device" }
    if devices.isEmpty {
        if entries.contains(where: { $0.1 == "unauthorized" }) { return QuestSnapshot(status: "unauthorized") }
        if entries.contains(where: { $0.1 == "offline" }) { return QuestSnapshot(status: "offline") }
        return QuestSnapshot(status: "none")
    }

    let usb = devices.filter { !isWifiSerial($0.0) }
    let wifi = devices.filter { isWifiSerial($0.0) }
    let wifiIP = wifi.filter { $0.0.contains(":") }
    let wifiMdns = wifi.filter { !$0.0.contains(":") }
    let wifiPick = wifiIP.isEmpty ? wifiMdns : wifiIP
    let serial = usb.first?.0 ?? wifiIP.first?.0 ?? devices[0].0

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
        "echo QROOT_VER=$(dumpsys package \(AppConst.appPkg) 2>/dev/null | grep -m1 versionName | cut -d= -f2)",
        "echo OTA_DISABLE=$(getprop persist.debug.oculus.disableota 2>/dev/null)",
        "echo OTA_ACTIVE=$(getprop persist.debug.oculus.disable_active_ota_override 2>/dev/null)",
        "echo OTA_PKG=$(pm list packages -d 2>/dev/null | grep com.oculus.updater | head -n 1)",
    ].joined(separator: "\n")

    let infoOut = Adb.run(adbPath, ["-s", serial, "shell", cmd], timeout: 10).output
    var info: [String: String] = [:]
    for raw in lines(infoOut) {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let m = firstMatch("^([A-Z_]+)=(.*)$", t) {
            info[m[1]] = m[2].trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    return QuestSnapshot(
        status: "device",
        info: info,
        serial: serial,
        usbSerial: usb.first?.0 ?? "",
        wifiSerial: wifiPick.first?.0 ?? ""
    )
}
