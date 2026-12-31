import SwiftUI
import AppKit

// ------------------------------------------------------------------ цвета
extension Color {
    init(hex: String) {
        let s = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let r = Double((v >> 16) & 0xFF) / 255.0
        let g = Double((v >> 8) & 0xFF) / 255.0
        let b = Double(v & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1)
    }
}

enum Palette {
    static let bg = Color(hex: "#070c16")
    static let card = Color(hex: "#101a2e")
    static let cardEdge = Color(hex: "#1f2e48")
    static let line = Color(hex: "#22304a")
    static let logbg = Color(hex: "#0a1222")
    static let text = Color(hex: "#e9effa")
    static let muted = Color(hex: "#8195b5")
    static let dim = Color(hex: "#5d7193")
    static let cyan = Color(hex: "#22d3ee")
    static let green = Color(hex: "#34d399")
    static let amber = Color(hex: "#fbbf24")
    static let red = Color(hex: "#f87171")
    static let violet = Color(hex: "#818cf8")
}

// ------------------------------------------------------------------ холст с координатной сеткой 960×520
struct Canvas<Content: View>: View {
    let w: CGFloat
    let h: CGFloat
    let content: () -> Content

    init(w: CGFloat, h: CGFloat, @ViewBuilder content: @escaping () -> Content) {
        self.w = w
        self.h = h
        self.content = content
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.frame(width: w, height: h)
            content()
        }
        .frame(width: w, height: h, alignment: .topLeading)
    }
}

// ------------------------------------------------------------------ картинка шлема
enum HeroAssets {
    static let image: Image = {
        if let url = Bundle.main.url(forResource: "quest3s_front", withExtension: "png"),
           let ns = NSImage(contentsOf: url) {
            return Image(nsImage: ns)
        }
        return Image(systemName: "visionpro")
    }()
}

struct HeroView: View {
    let connected: Bool
    let glow: Color?
    let factor: Double

    var body: some View {
        ZStack {
            if connected, let glow = glow {
                Ellipse()
                    .fill(glow)
                    .frame(width: 316, height: 250)
                    .blur(radius: 28)
                    .opacity(0.72 * factor)
            }
            HeroAssets.image
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 330, height: 273)
                .saturation(connected ? 1.0 : 0.06)
                .brightness(connected ? 0.0 : -0.32)
                .opacity(connected ? 1.0 : 0.58)
        }
        .frame(width: 330, height: 273)
    }
}

struct StatusPill: View {
    let text: String
    let dot: Color
    let fill: Color
    let edge: Color
    let fg: Color

    var body: some View {
        ZStack {
            Capsule()
                .fill(fill)
                .overlay(Capsule().stroke(edge, lineWidth: 1))
                .frame(width: 300, height: 36)
            HStack(spacing: 12) {
                Circle().fill(dot).frame(width: 14, height: 14)
                Text(text)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(fg)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.leading, 30)
            .frame(width: 300, height: 36)
        }
        .frame(width: 300, height: 36)
    }
}

struct LeftState {
    var connected: Bool = false
    var rootActive: Bool = false
    var pillText: String = "Шлем не найден"
    var pillDot: Color = Palette.muted
    var pillFill: Color = Color(hex: "#152135")
    var pillEdge: Color = Color(hex: "#263956")
    var pillFG: Color = Color(hex: "#9fb3d1")
    var glowColor: Color? = nil
    var title: String = "Шлем не подключён"
    var subtitle: String = "Подключите шлем по USB и разрешите отладку"
}

struct LeftCard: View {
    let state: LeftState
    let pulse: Double

    var body: some View {
        Canvas(w: 360, h: 524) {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Palette.card)
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Palette.cardEdge, lineWidth: 1))
                .frame(width: 360, height: 524)
            HeroView(connected: state.connected, glow: state.glowColor, factor: pulse)
                .position(x: 180, y: 156)
            StatusPill(text: state.pillText, dot: state.pillDot, fill: state.pillFill, edge: state.pillEdge, fg: state.pillFG)
                .position(x: 180, y: 322)
            Text(state.title)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(Palette.text)
                .lineLimit(1)
                .position(x: 180, y: 362)
            Text(state.subtitle)
                .font(.system(size: 11))
                .foregroundColor(Palette.muted)
                .lineLimit(1)
                .position(x: 180, y: 384)
            Rectangle()
                .fill(Palette.line)
                .frame(width: 272, height: 1)
                .position(x: 180, y: 424)
            Text("Root рантаймовый — разделы не изменяются.")
                .font(.system(size: 11))
                .foregroundColor(Palette.dim)
                .position(x: 180, y: 446)
            Text("После перезагрузки шлема root пропадёт.")
                .font(.system(size: 11))
                .foregroundColor(Palette.dim)
                .position(x: 180, y: 468)
            Text("Проба KASLR  →  эксплойт  →  Magisk")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(Palette.line)
                .position(x: 180, y: 500)
        }
    }
}

struct HeaderView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topTrailing) {
                Text("PryanikQuestROOT")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(Palette.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("v\(AppConst.version)")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Palette.muted)
                    .offset(y: 9)
            }
            Text("Meta Quest 3S  ·  build \(AppConst.deviceBuild)  ·  kernel \(AppConst.deviceKernel)")
                .font(.system(size: 11))
                .foregroundColor(Palette.muted)
                .padding(.top, 7)
            Spacer(minLength: 0)
        }
        .frame(width: 550, height: 62, alignment: .topLeading)
    }
}

struct DeviceCard: View {
    let rows: [(String, String, Color)]

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Palette.card)
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Palette.cardEdge, lineWidth: 1))
                .frame(width: 550, height: 232)
            Text("Устройство")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(Palette.muted)
                .offset(x: 22, y: 12)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 0) {
                        Text(row.0)
                            .font(.system(size: 11))
                            .foregroundColor(Palette.muted)
                            .frame(width: 138, height: 20, alignment: .leading)
                        Text(row.1)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(row.2)
                            .lineLimit(1)
                            .frame(height: 20, alignment: .leading)
                        Spacer(minLength: 0)
                    }
                }
            }
            .offset(x: 22, y: 27.5)
        }
        .frame(width: 550, height: 232, alignment: .topLeading)
    }
}

struct ActionButton: View {
    let title: String
    var width: CGFloat = 176
    var height: CGFloat = 42
    var radius: CGFloat = 15
    var fontSize: CGFloat = 13
    let color: Color
    let hover: Color
    let fg: Color
    var enabled: Bool = true
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: fontSize, weight: .bold))
                .foregroundColor(enabled ? fg : Palette.dim)
                .frame(width: width, height: height)
                .background(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(enabled ? (hovering ? hover : color) : Color(hex: "#1c2a42"))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .stroke(enabled ? Color.white.opacity(hovering ? 0.31 : 0.18) : Color(hex: "#2a3d5c"), lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: radius))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .onHover { hovering = $0 }
    }
}

struct LogCard: View {
    @ObservedObject var model: AppModel
    @State private var copyHover = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Palette.card)
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Palette.cardEdge, lineWidth: 1))
                .frame(width: 550, height: 130)
            Text("Лог")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(Palette.muted)
                .offset(x: 20, y: 10)
            Button(action: { model.copyLog() }) {
                Text("копировать")
                    .font(.system(size: 11))
                    .foregroundColor(copyHover ? Palette.cyan : Palette.dim)
            }
            .buttonStyle(.plain)
            .onHover { copyHover = $0 }
            .frame(width: 526, alignment: .trailing)
            .offset(x: 12, y: 10)

            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    LazyVStack(alignment: .leading, spacing: 1) {
                        ForEach(Array(model.logs.enumerated()), id: \.offset) { idx, line in
                            Text(line.isEmpty ? " " : line)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(Color(hex: "#c9d8ee"))
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id(idx)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                }
                .background(Palette.logbg)
                .overlay(Rectangle().stroke(Color(hex: "#1d2c46"), lineWidth: 1))
                .onChange(of: model.logs.count) { _, newCount in
                    if newCount > 0 { proxy.scrollTo(newCount - 1, anchor: .bottom) }
                }
            }
            .frame(width: 526, height: 92)
            .offset(x: 12, y: 30)
        }
        .frame(width: 550, height: 130, alignment: .topLeading)
    }
}

struct WifiDialog: View {
    @ObservedObject var model: AppModel
    @FocusState private var focused: Bool

    var body: some View {
        Canvas(w: 960, h: 564) {
            Color.black.opacity(0.35).frame(width: 960, height: 564)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Palette.card)
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Palette.cardEdge, lineWidth: 1))
                    .frame(width: 400, height: 190)
                Text("IP шлема")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Palette.text)
                    .offset(x: 24, y: 22)
                TextField("", text: $model.wifiIP)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16))
                    .foregroundColor(Palette.text)
                    .padding(.horizontal, 8)
                    .frame(width: 352, height: 34)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color(hex: "#0b1426")))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Palette.cyan.opacity(0.6), lineWidth: 1))
                    .focused($focused)
                    .onSubmit { model.confirmWifiDialog() }
                    .offset(x: 24, y: 50)
                HStack(spacing: 12) {
                    ActionButton(title: "Запустить", width: 160, height: 44, fontSize: 13,
                                 color: Palette.violet, hover: Color(hex: "#a5b4fc"), fg: Color(hex: "#0c1130")) {
                        model.confirmWifiDialog()
                    }
                    ActionButton(title: "Отмена", width: 140, height: 44, fontSize: 13,
                                 color: Color(hex: "#24344f"), hover: Color(hex: "#31456a"), fg: Color(hex: "#dbe6f7")) {
                        model.cancelWifiDialog()
                    }
                    Spacer(minLength: 0)
                }
                .offset(x: 24, y: 112)
            }
            .frame(width: 400, height: 190, alignment: .topLeading)
            .offset(x: 280, y: 187)
        }
        .onAppear { focused = true }
        .onExitCommand { model.cancelWifiDialog() }
    }
}

// ------------------------------------------------------------------ окно обновления
struct UpdateDialog: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Canvas(w: 960, h: 564) {
            Color.black.opacity(0.35).frame(width: 960, height: 564)
            if case let .available(tag, _, _)? = model.updateDialog {
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Palette.card)
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Palette.cardEdge, lineWidth: 1))
                        .frame(width: 430, height: 200)
                    Text("Доступно обновление")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Palette.text)
                        .offset(x: 24, y: 22)
                    Text("Версия \(tag) (у вас v\(AppConst.version))")
                        .font(.system(size: 12))
                        .foregroundColor(Palette.muted)
                        .offset(x: 24, y: 50)
                    Text(model.updateDownloading ? "Загрузка…" : "Скачать новую версию?")
                        .font(.system(size: 12))
                        .foregroundColor(Palette.muted)
                        .offset(x: 24, y: 72)
                    HStack(spacing: 12) {
                        ActionButton(title: "Отмена", width: 150, height: 44, fontSize: 13,
                                     color: Color(hex: "#24344f"), hover: Color(hex: "#31456a"),
                                     fg: Color(hex: "#dbe6f7"), enabled: !model.updateDownloading) {
                            model.dismissUpdateDialog()
                        }
                        ActionButton(title: "Загрузить", width: 170, height: 44, fontSize: 13,
                                     color: Palette.cyan, hover: Color(hex: "#67e8f9"),
                                     fg: Color(hex: "#04202a"), enabled: !model.updateDownloading) {
                            model.downloadAppUpdate()
                        }
                        Spacer(minLength: 0)
                    }
                    .offset(x: 24, y: 120)
                }
                .frame(width: 430, height: 200, alignment: .topLeading)
                .offset(x: 265, y: 182)
            } else if case let .message(title, text)? = model.updateDialog {
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Palette.card)
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Palette.cardEdge, lineWidth: 1))
                        .frame(width: 430, height: 190)
                    Text(title)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Palette.text)
                        .offset(x: 24, y: 22)
                    Text(text)
                        .font(.system(size: 12))
                        .foregroundColor(Palette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(width: 382, alignment: .leading)
                        .offset(x: 24, y: 50)
                    ActionButton(title: "ОК", width: 150, height: 44, fontSize: 13,
                                 color: Palette.cyan, hover: Color(hex: "#67e8f9"),
                                 fg: Color(hex: "#04202a")) {
                        model.dismissUpdateDialog()
                    }
                    .offset(x: 24, y: 122)
                }
                .frame(width: 430, height: 190, alignment: .topLeading)
                .offset(x: 265, y: 187)
            }
        }
        .onExitCommand { model.dismissUpdateDialog() }
    }
}

// ------------------------------------------------------------------ главный экран
struct ContentView: View {
    @ObservedObject var model: AppModel
    private let pulseFactors: [Double] = [0.35, 0.6, 0.85, 1.0, 0.85, 0.6]

    var body: some View {
        let info = model.info
        let connected = model.status == "device"
        let su = info["SU"] ?? ""
        let idt = info["ID"] ?? ""
        let rootActive = connected && (su.hasPrefix("uid=0") || idt.contains("uid=0"))
        let modelName = info["MODEL"] ?? ""
        let kernel = info["KERNEL"] ?? ""
        let build = info["BUILD"] ?? ""
        let boot = info["BOOT_ID"] ?? ""
        let batt = info["BATT"] ?? ""
        let enf = info["ENFORCE"] ?? ""
        let wlan = (info["WLAN"] ?? "").components(separatedBy: "/").first ?? ""
        let compatible = (modelName == AppConst.deviceName && kernel == AppConst.deviceKernel && build == AppConst.deviceBuild)
        let left = leftState(connected: connected, rootActive: rootActive, modelName: modelName, serial: model.serial, boot: boot)
        let rows = deviceRows(connected: connected, rootActive: rootActive, modelName: modelName, kernel: kernel,
                              build: build, boot: boot, batt: batt, enf: enf, wlan: wlan, compatible: compatible)
        let canRoot = connected && !model.busy
        let otaBlocked = model.otaBlocked
        let pulse = pulseFactors[model.pulseIndex % pulseFactors.count]

        Canvas(w: 960, h: 564) {
            Palette.bg.frame(width: 960, height: 564)
            LeftCard(state: left, pulse: pulse).offset(x: 20, y: 20)
            HeaderView().offset(x: 392, y: 14)
            DeviceCard(rows: rows).offset(x: 392, y: 78)
            HStack(spacing: 11) {
                ActionButton(title: "Root по USB", color: Color(hex: "#2dd4bf"), hover: Color(hex: "#5eead4"),
                             fg: Color(hex: "#03231f"), enabled: canRoot) {
                    model.requestRoot(mode: "usb")
                }
                ActionButton(title: "Root по Wi-Fi", color: Palette.violet, hover: Color(hex: "#a5b4fc"),
                             fg: Color(hex: "#0c1130"), enabled: canRoot) {
                    model.requestRoot(mode: "wifi")
                }
                ActionButton(title: "Обновить", color: Color(hex: "#24344f"), hover: Color(hex: "#31456a"),
                             fg: Color(hex: "#dbe6f7"), enabled: true) {
                    model.onRefresh()
                }
            }
            .offset(x: 392, y: 316)
            HStack(spacing: 12) {
                ActionButton(title: otaBlocked ? "Вернуть обновление ОС" : "Заблокировать обновление",
                             width: 269, color: otaBlocked ? Color(hex: "#24344f") : Palette.amber,
                             hover: otaBlocked ? Color(hex: "#31456a") : Color(hex: "#fde68a"),
                             fg: otaBlocked ? Color(hex: "#dbe6f7") : Color(hex: "#2b1e00"),
                             enabled: connected && !model.busy) {
                    model.toggleOTAUpdates()
                }
                ActionButton(title: "Проверить обновления", width: 269,
                             color: Color(hex: "#24344f"), hover: Color(hex: "#31456a"),
                             fg: Color(hex: "#dbe6f7"), enabled: true) {
                    model.checkForAppUpdate(manual: true)
                }
            }
            .offset(x: 392, y: 366)
            LogCard(model: model).offset(x: 392, y: 416)
            if model.showWifiDialog {
                WifiDialog(model: model)
            }
            if model.updateDialog != nil {
                UpdateDialog(model: model)
            }
        }
        .frame(width: 960, height: 564)
        .background(Palette.bg)
        .preferredColorScheme(.dark)
    }

    private func leftState(connected: Bool, rootActive: Bool, modelName: String, serial: String, boot: String) -> LeftState {
        switch model.status {
        case "device":
            var s = LeftState()
            s.connected = true
            s.rootActive = rootActive
            if rootActive {
                s.pillText = "Шлем подключён  ·  ROOT активен"
                s.pillDot = Palette.green
                s.pillFill = Color(hex: "#0f2b26")
                s.pillEdge = Color(hex: "#1c5c4d")
                s.pillFG = Color(hex: "#86efac")
                s.glowColor = Palette.green
            } else {
                s.pillText = "Шлем подключён"
                s.pillDot = Palette.cyan
                s.pillFill = Color(hex: "#0f2536")
                s.pillEdge = Color(hex: "#1e4e6e")
                s.pillFG = Color(hex: "#a5f3fc")
                s.glowColor = Palette.cyan
            }
            s.title = modelName == "panther" ? "Meta Quest 3S  ·  panther" : (modelName.isEmpty ? "Устройство" : modelName)
            s.subtitle = serial + (boot.isEmpty ? "" : "  ·  Boot " + String(boot.prefix(8)))
            return s
        case "unauthorized":
            var s = LeftState()
            s.pillText = "Ожидает разрешения"
            s.pillDot = Palette.amber
            s.pillFill = Color(hex: "#2e2610")
            s.pillEdge = Color(hex: "#66541a")
            s.pillFG = Color(hex: "#fde68a")
            s.subtitle = "Подтвердите USB-отладку на шлеме"
            return s
        case "offline":
            var s = LeftState()
            s.pillText = "Шлем offline"
            s.pillDot = Palette.amber
            s.pillFill = Color(hex: "#2e2610")
            s.pillEdge = Color(hex: "#66541a")
            s.pillFG = Color(hex: "#fde68a")
            s.subtitle = "Переподключите кабель или включите отладку"
            return s
        default:
            return LeftState()
        }
    }

    private func deviceRows(connected: Bool, rootActive: Bool, modelName: String, kernel: String,
                            build: String, boot: String, batt: String, enf: String, wlan: String,
                            compatible: Bool) -> [(String, String, Color)] {
        let dim = Palette.dim
        let dash = "—"
        let modelText: String
        let modelColor: Color
        let kernelText: String
        let buildText: String
        let bootText: String
        let battText: String
        let selinuxText: String
        let selinuxColor: Color
        let rootText: String
        let rootColor: Color
        var wifiText = dash
        var wifiColor = dim
        var appText = dash
        var appColor = dim
        var otaText = dash
        var otaColor = dim

        if connected {
            modelText = modelName == "panther" ? "Meta Quest 3S (panther)" : (modelName.isEmpty ? dash : modelName)
            modelColor = compatible ? Palette.green : Palette.amber
            kernelText = kernel.isEmpty ? dash : kernel
            buildText = build.isEmpty ? dash : build
            bootText = boot.isEmpty ? dash : String(boot.prefix(8))
            battText = batt.isEmpty ? dash : batt + "%"
            selinuxText = enf.isEmpty ? dash : enf
            selinuxColor = enf == "Permissive" ? Palette.green : Palette.text
            rootText = rootActive ? "активен" : "не получен"
            rootColor = rootActive ? Palette.green : Color(hex: "#93a5c4")
            otaText = model.otaBlocked ? "заблокированы" : "включены"
            otaColor = model.otaBlocked ? Palette.green : Palette.amber

            if !model.wifiSerial.isEmpty {
                wifiText = model.wifiSerial
                wifiColor = Palette.green
            } else if !wlan.isEmpty {
                wifiText = "выкл  ·  IP " + wlan
                wifiColor = Color(hex: "#93a5c4")
            } else {
                wifiText = "выключен"
                wifiColor = dim
            }

            let qv = model.info["QROOT_VER"] ?? ""
            if qv.isEmpty {
                appText = "не установлено"
                appColor = Palette.amber
            } else if let tag = model.releaseTag, verLess(parseVer(qv), parseVer(tag)) {
                appText = "v\(qv) → \(tag)"
                appColor = Palette.amber
            } else if model.releaseTag != nil {
                appText = "v\(qv)  ✓"
                appColor = Palette.green
            } else {
                appText = "v\(qv)"
                appColor = Palette.text
            }
        } else {
            modelText = dash; modelColor = dim
            kernelText = dash; buildText = dash; bootText = dash; battText = dash
            selinuxText = dash; selinuxColor = dim
            rootText = dash; rootColor = dim
        }

        return [
            ("Модель", modelText, modelColor),
            ("Ядро", kernelText, connected ? Palette.text : dim),
            ("Сборка", buildText, connected ? Palette.text : dim),
            ("Boot ID", bootText, connected ? Palette.text : dim),
            ("Батарея", battText, connected ? Palette.text : dim),
            ("SELinux", selinuxText, selinuxColor),
            ("Root", rootText, rootColor),
            ("Обновления ОС", otaText, otaColor),
            ("Wi-Fi ADB", wifiText, wifiColor),
            ("Приложение", appText, appColor),
        ]
    }
}
