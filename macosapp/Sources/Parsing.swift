import Foundation

// ------------------------------------------------------------------ константы приложения
enum AppConst {
    static let version = "1.0.4"
    static let deviceName = "panther"
    static let deviceBuild = "4183210031400610"
    static let deviceKernel = "5.10.252-ge3ce31dc3774"
    static let staticCtype: UInt64 = 0xffffffc009edf178
    static let maxSlide: UInt64 = 0x3f0000000000
    static let slideMask: UInt64 = 0x1fffff

    static let assetNames: [String] = [
        "wq7x_run", "wq7x_kprobe", "buffter_payload.sh", "session.sh", "singularity_magisk.sh",
        "guard.sh", "librootbeer_su.so", "singularity-Magisk.apk", "asuid", "submount", "fixdir",
        "rb_daemon", "rb_su",
    ]

    static let expectedHashes: [String: String] = [
        "wq7x_run": "803c197d71654866a576daa7ef7ce1ac17ac93a5d4b7a68ecbb16250d5e2792e",
        "wq7x_kprobe": "343771e9a7429ce899b42a13d004155a143fc460fdcccaeffcfca0a144013b82",
        "buffter_payload.sh": "d16fbee12664b61578556a638b6a4c6c1060613051e412d0e1ce6ae4091883b3",
        "session.sh": "dec2451f1f59811d4541045f2f43d69d47531ae7de2547522d8f53b9e22432d3",
        "singularity_magisk.sh": "9be9239aca86544bbd06ff7311e07ea201045ac05cf47e5a2651473dd95db379",
        "guard.sh": "a1987bfb408706e4b4480dfcc178362109af05e704adad0d60e98614a7cac98f",
        "librootbeer_su.so": "cbf45960c2087c48b8e612e9bdec15fef161efa536d42be0eb57f1f0ab9dc04c",
        "singularity-Magisk.apk": "bbf0a5ffa7f170f0a5304facab5b3968add50101e2aff09ecc0e6c9f61580e03",
        "asuid": "fa951279fb7f4aa598664a1813bc90e9b0116d00305cc625907e2d9c5df00df5",
        "submount": "699d02403ebe0fe36e0367292fd87bd056cce9a4dc99b5037e77db4d83bfebf1",
        "fixdir": "7bd0b0ec1bcb0e2605a232a550c6991a2ca484e1b0610a88933e732f2d52066c",
        "rb_daemon": "aa0235f228ecdd48d743d0f32bdd1d23567f865a11e6d9846c11d1887a23e3f9",
        "rb_su": "9e43f3e238aebfd4c802a1ad57488a9d3fda839a3964d7507a77dd0fa1f35a5c",
    ]

    static let repo = "pryanik-corp/PryanikQuestROOT"
    static let appPkg = "com.pryanik.questroot"
    static let latestAPI = URL(string: "https://api.github.com/repos/pryanik-corp/PryanikQuestROOT/releases/latest")!
    static let releasesPage = "https://github.com/pryanik-corp/PryanikQuestROOT/releases/latest"
}

// ------------------------------------------------------------------ нормализация и regex-помощники
func normalize(_ s: String) -> String {
    s.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
}

func lines(_ s: String) -> [String] {
    normalize(s).components(separatedBy: "\n")
}

func regexMatches(_ pattern: String, _ text: String, options: NSRegularExpression.Options = []) -> [[String]] {
    guard let re = try? NSRegularExpression(pattern: pattern, options: options) else { return [] }
    let ns = text as NSString
    return re.matches(in: text, options: [], range: NSRange(location: 0, length: ns.length)).map { m in
        (0..<m.numberOfRanges).map { i in
            let r = m.range(at: i)
            return r.location == NSNotFound ? "" : ns.substring(with: r)
        }
    }
}

func firstMatch(_ pattern: String, _ text: String, options: NSRegularExpression.Options = []) -> [String]? {
    guard let re = try? NSRegularExpression(pattern: pattern, options: options) else { return nil }
    let ns = text as NSString
    guard let m = re.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)) else { return nil }
    return (0..<m.numberOfRanges).map { i in
        let r = m.range(at: i)
        return r.location == NSNotFound ? "" : ns.substring(with: r)
    }
}

func hasMatch(_ pattern: String, _ text: String, options: NSRegularExpression.Options = []) -> Bool {
    guard let re = try? NSRegularExpression(pattern: pattern, options: options) else { return false }
    let ns = text as NSString
    return re.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)) != nil
}

func escaped(_ s: String) -> String { NSRegularExpression.escapedPattern(for: s) }

/// Ищет строку вида `NAME=value` (аналог Get-Marked из root.ps1).
func marked(_ text: String, _ name: String) -> String {
    for line in lines(text) {
        if line.hasPrefix(name + "=") {
            return String(line.dropFirst(name.count + 1)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
    return ""
}

/// Последние `count` непустых строк (аналог Get-TailText).
func tailText(_ text: String, _ count: Int) -> String {
    let nonEmpty = lines(text).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    if nonEmpty.count <= count { return nonEmpty.joined(separator: "\n") }
    return nonEmpty.suffix(count).joined(separator: "\n")
}

/// Имя файла на шлеме (buffter_payload.sh кладётся как cranberry_payload.sh).
func deviceFileName(_ asset: String) -> String {
    asset == "buffter_payload.sh" ? "cranberry_payload.sh" : asset
}

// ------------------------------------------------------------------ KASLR WARNING
struct WarnBlock {
    var preds = false
    var comm = false
    var x28: UInt64 = 0
    var stamp = ""
}

/// Аналог Get-FilterWarn: ищет последний блок WARNING: CPU ... process_preds+0x6c8 с Comm: wq7x_kprobe.
func filterWarn(_ logText: String) -> WarnBlock? {
    var blocks: [WarnBlock] = []
    var cur: WarnBlock? = nil
    for raw in lines(logText) {
        let t = raw.replacingOccurrences(of: "\\s+$", with: "", options: .regularExpression)
        if t.contains("WARNING: CPU:") {
            if let c = cur { blocks.append(c) }
            var b = WarnBlock()
            if let m = firstMatch("^(\\d\\d-\\d\\d \\d\\d:\\d\\d:\\d\\d)", t) { b.stamp = m[1] }
            b.preds = t.contains("process_preds+0x6c8")
            cur = b
        } else if var c = cur {
            if hasMatch("---\\[ end trace", t) {
                blocks.append(c)
                cur = nil
            } else {
                if t.contains("Comm: wq7x_kprobe") { c.comm = true }
                if let m = firstMatch("x28:\\s*([0-9a-fA-F]{8,16})", t), let v = UInt64(m[1], radix: 16) {
                    c.x28 = v
                }
                cur = c
            }
        }
    }
    if let c = cur { blocks.append(c) }
    let good = blocks.filter { $0.preds && $0.comm && $0.x28 != 0 && !$0.stamp.isEmpty }
    return good.last
}

/// Вычисляет KASLR slide из x28 (аналог блока проверок в root.ps1).
func computeSlide(x28: UInt64) -> (slide: UInt64, hex: String, error: String?) {
    if x28 <= AppConst.staticCtype {
        return (0, "", "x28=\(String(x28, radix: 16)) меньше статического _ctype. Перезагрузите шлем.")
    }
    let slide = x28 - AppConst.staticCtype
    if slide & AppConst.slideMask != 0 {
        return (0, "", "Slide не выровнен на 2 МиБ: \(String(slide, radix: 16)). Перезагрузите шлем.")
    }
    if slide == 0 || slide > AppConst.maxSlide {
        return (0, "", "Slide неправдоподобен: \(String(slide, radix: 16)). Перезагрузите шлем.")
    }
    return (slide, String(slide, radix: 16), nil)
}

// ------------------------------------------------------------------ версии
func parseVer(_ s: String) -> [Int] {
    var nums = regexMatches("\\d+", s).prefix(4).compactMap { Int($0[0]) }
    while nums.count > 1 && nums.last == 0 { nums.removeLast() }
    return nums
}

func verLess(_ a: [Int], _ b: [Int]) -> Bool {
    let n = max(a.count, b.count)
    for i in 0..<n {
        let x = i < a.count ? a[i] : 0
        let y = i < b.count ? b[i] : 0
        if x != y { return x < y }
    }
    return false
}

// ------------------------------------------------------------------ самопроверка парсеров
func runSelfTests() -> Int32 {
    var failures = 0
    func check(_ name: String, _ cond: Bool) {
        print((cond ? "ok   " : "FAIL ") + name)
        if !cond { failures += 1 }
    }

    // 1. Get-Marked
    let pre = "BOOT_ID=abc-123\nDEVICE=panther\nKERNEL=5.10.252-ge3ce31dc3774\nBUILD=4183210031400610\n"
    check("marked BOOT_ID", marked(pre, "BOOT_ID") == "abc-123")
    check("marked DEVICE", marked(pre, "DEVICE") == "panther")
    check("marked missing", marked(pre, "NOPE") == "")

    // 2. filterWarn: старый/битый блок отбрасывается, берётся последний корректный
    let kernelLog = """
    12-31 01:00:00 WARNING: CPU: 1 PID: 1234 at core.c:1 process_preds+0x6c8/0x80
    12-31 01:00:00 Comm: wq7x_kprobe
    12-31 01:00:00 x28: ffffffc009edf178 x27: 0
    12-31 01:00:00 ---[ end trace 1 ]---
    12-31 01:02:03 WARNING: CPU: 2 PID: 2345 at core.c:1 process_preds+0x6c8/0x80
    12-31 01:02:03 CPU: 2 PID: 2345 Comm: wq7x_kprobe
    12-31 01:02:03 x28: ffffffc00a8df178 x27: 0
    12-31 01:02:03 ---[ end trace 2 ]---
    WARNING: CPU: 0 PID: 1 at other+0x1/0x2
    Comm: wq7x_kprobe
    x28: ffffffc00b000000
    """
    let w = filterWarn(kernelLog)
    check("filterWarn last valid block", w?.stamp == "12-31 01:02:03")
    check("filterWarn x28", w?.x28 == 0xffffffc00a8df178)
    check("filterWarn ignores other warning", filterWarn("WARNING: CPU: 0 PID: 1\nComm: wq7x_kprobe\nx28: ffffffc00b000000\n") == nil)
    check("filterWarn empty", filterWarn("no warnings here") == nil)

    // 3. computeSlide
    let okSlide = computeSlide(x28: 0xffffffc009edf178 + 0x200000 * 3)
    check("slide ok", okSlide.error == nil && okSlide.slide == 0x600000 && okSlide.hex == "600000")
    check("slide too small", computeSlide(x28: 0xffffffc009edf178).error != nil)
    check("slide unaligned", computeSlide(x28: 0xffffffc009edf178 + 0x100).error != nil)
    let bigSlide = computeSlide(x28: 0xffffffc009edf178 + 0x3fe0000000)
    check("slide big", bigSlide.error == nil && bigSlide.slide == 0x3fe0000000 && bigSlide.hex == "3fe0000000")

    // 4. tailText
    check("tailText", tailText("a\n\nb\nc\nd", 2) == "c\nd")

    // 5. deviceFileName
    check("deviceFileName", deviceFileName("buffter_payload.sh") == "cranberry_payload.sh" && deviceFileName("rb_su") == "rb_su")

    // 6. версии
    check("parseVer", parseVer("v1.2.0") == [1, 2] && parseVer("1.0.0") == [1] && verLess([1, 0], [1, 0, 1]))
    check("verLess equal", !verLess([1, 2], [1, 2, 0]))
    check("verLess newer", !verLess([1, 10], [1, 9]) && verLess([1, 9], [1, 10]))

    // 7. marked-регекс из root.ps1: BOOT_ID actual=...
    check("bootId contains check", "1 BOOT_ID actual=abc-123 foo".contains("BOOT_ID actual=abc-123"))

    print(failures == 0 ? "SELF-TEST PASSED" : "SELF-TEST FAILED: \(failures)")
    return failures == 0 ? 0 : 1
}
