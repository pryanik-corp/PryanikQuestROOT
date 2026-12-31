import SwiftUI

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

extension View {
    func pqCard() -> some View {
        self
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Palette.card)
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Palette.cardEdge, lineWidth: 1))
            )
    }
}

struct PQButton: View {
    let title: String
    var color: Color
    var fg: Color
    var enabled: Bool = true
    var height: CGFloat = 46
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(enabled ? fg : Palette.dim)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(enabled ? color : Color(hex: "#1c2a42"))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(enabled ? 0.18 : 0.06), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct ContentView: View {
    @ObservedObject var model: QuestModel

    var body: some View {
        let info = model.info
        let su = info["SU"] ?? ""
        let idt = info["ID"] ?? ""
        let rootActive = model.connected && (su.contains("uid=0") || idt.contains("uid=0"))
        let modelName = info["MODEL"] ?? ""
        let kernel = info["KERNEL"] ?? ""
        let build = info["BUILD"] ?? ""
        let boot = info["BOOT_ID"] ?? ""
        let batt = info["BATT"] ?? ""
        let enf = info["ENFORCE"] ?? ""
        let wlan = (info["WLAN"] ?? "").components(separatedBy: "/").first ?? ""
        let compatible = model.connected && modelName == AppConst.deviceName && kernel == AppConst.deviceKernel && build == AppConst.deviceBuild

        ZStack {
            Palette.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    connectCard
                    statusPill(rootActive: rootActive)
                    deviceCard(rootActive: rootActive, compatible: compatible, modelName: modelName, kernel: kernel,
                               build: build, boot: boot, batt: batt, enf: enf, wlan: wlan)
                    rootSection(rootActive: rootActive, compatible: compatible)
                    updatesSection
                    logCard
                    Text("Root рантаймовый: разделы не изменяются, после перезагрузки шлема root пропадёт. Только для личного устройства.")
                        .font(.system(size: 11))
                        .foregroundColor(Palette.dim)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.bottom, 8)
                }
                .padding(16)
            }
        }
        .preferredColorScheme(.dark)
        .alert(item: $model.updateAlert) { alert in
            if alert.isUpdate {
                return Alert(
                    title: Text(alert.title),
                    message: Text(alert.message),
                    primaryButton: .default(Text("Загрузить")) { model.openReleasePage() },
                    secondaryButton: .cancel(Text("Отмена"))
                )
            }
            return Alert(
                title: Text(alert.title),
                message: Text(alert.message),
                dismissButton: .default(Text("ОК"))
            )
        }
    }

    // MARK: - шапка

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text("PryanikQuestROOT")
                    .font(.system(size: 28, weight: .heavy))
                    .foregroundColor(Palette.text)
                Spacer()
                Text("v\(AppConst.version)")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Palette.muted)
            }
            Text("iPhone · Wi-Fi ADB · Meta Quest 3S (panther)")
                .font(.system(size: 12.5))
                .foregroundColor(Palette.muted)
            Text("build \(AppConst.deviceBuild) · kernel \(AppConst.deviceKernel)")
                .font(.system(size: 11))
                .foregroundColor(Palette.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .padding(.top, 4)
    }

    // MARK: - подключение

    private var canPair: Bool {
        let codeOK = model.pairingCode.count == 6 && model.pairingCode.allSatisfy { $0.isNumber }
        let manualHost = model.host.trimmingCharacters(in: .whitespacesAndNewlines)
        let manualPort = UInt16(model.pairingPort.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        return codeOK && !model.busy && (model.pairingService != nil || (!manualHost.isEmpty && manualPort != 0))
    }

    private var connectCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Подключение по коду · Wireless debugging")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Palette.muted)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(model.pairingService != nil ? Palette.green : Palette.amber)
                        .frame(width: 7, height: 7)
                    Text(model.pairingService.map { "Порт сопряжения найден: \($0.address)" }
                         ?? "Порт сопряжения: не найден — откройте на шлеме «Сопряжение по коду»")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(model.pairingService != nil ? Palette.text : Palette.muted)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                HStack(spacing: 6) {
                    Circle()
                        .fill(model.connectService != nil ? Palette.green : Palette.dim)
                        .frame(width: 7, height: 7)
                    Text(model.connectService.map { "Порт подключения (TLS 1.3): \($0.address)" }
                         ?? "Порт подключения (TLS 1.3): поиск в сети…")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(model.connectService != nil ? Palette.text : Palette.muted)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
            }

            HStack(alignment: .bottom, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("IP шлема")
                        .font(.system(size: 11))
                        .foregroundColor(Palette.dim)
                    TextField("192.168.1.50", text: $model.host)
                        .keyboardType(.numbersAndPunctuation)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(size: 17, weight: .semibold, design: .monospaced))
                        .foregroundColor(Palette.text)
                        .padding(.horizontal, 10)
                        .frame(height: 44)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: "#0b1426")))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.cyan.opacity(0.35), lineWidth: 1))
                        .disabled(model.busy)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Порт сопряжения")
                        .font(.system(size: 11))
                        .foregroundColor(Palette.dim)
                    TextField("порт", text: $model.pairingPort)
                        .keyboardType(.numberPad)
                        .font(.system(size: 17, weight: .semibold, design: .monospaced))
                        .foregroundColor(Palette.text)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 6)
                        .frame(width: 92, height: 44)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: "#0b1426")))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.cyan.opacity(0.35), lineWidth: 1))
                        .disabled(model.busy)
                        .onChange(of: model.pairingPort) { v in
                            let digits = String(v.filter { $0.isNumber }.prefix(5))
                            if digits != v { model.pairingPort = digits }
                        }
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Код с экрана шлема (6 цифр)")
                    .font(.system(size: 11))
                    .foregroundColor(Palette.dim)
                TextField("123456", text: $model.pairingCode)
                    .keyboardType(.numberPad)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(size: 22, weight: .bold, design: .monospaced))
                    .foregroundColor(Palette.text)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 10)
                    .frame(height: 50)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: "#0b1426")))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.green.opacity(0.45), lineWidth: 1))
                    .disabled(model.busy)
                    .onChange(of: model.pairingCode) { v in
                        let digits = String(v.filter { $0.isNumber }.prefix(6))
                        if digits != v { model.pairingCode = digits }
                    }
            }

            PQButton(
                title: model.busy ? "Выполняется…" : "Сопрячь и подключиться",
                color: Palette.green,
                fg: Color(hex: "#03231f"),
                enabled: canPair
            ) {
                model.pairAndConnect()
            }

            HStack(spacing: 10) {
                PQButton(
                    title: "Обновить порты",
                    color: Color(hex: "#24344f"),
                    fg: Color(hex: "#dbe6f7"),
                    enabled: !model.busy
                ) {
                    model.startDiscovery()
                }
                PQButton(
                    title: model.connected ? "Отключиться" : "Подключиться",
                    color: model.connected ? Color(hex: "#24344f") : Palette.cyan,
                    fg: model.connected ? Color(hex: "#dbe6f7") : Color(hex: "#04202a"),
                    enabled: !model.busy
                ) {
                    if model.connected { model.disconnect() } else { model.connect() }
                }
            }
            if model.connected {
                PQButton(
                    title: "Обновить состояние",
                    color: Color(hex: "#24344f"),
                    fg: Color(hex: "#dbe6f7"),
                    enabled: !model.busy,
                    height: 38
                ) {
                    model.refresh()
                }
            }

            Text("1) На шлеме откройте «Беспроводная отладка» → «Сопряжение по коду» — появятся 6 цифр и порт сопряжения (приложение найдёт его в сети само).\n2) Введите код и нажмите «Сопрячь и подключиться»: TLS 1.3 → SPAKE2 → ключ ADB сохраняется в связке ключей, далее подключение идёт по TLS на порт _adb-tls-connect._tcp.\n3) Если порт не находится, вручную впишите IP шлема, порт сопряжения (для сопряжения) и порт подключения из экрана «Беспроводная отладка» в поле ниже.")
                .font(.system(size: 11))
                .foregroundColor(Palette.dim)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .bottom, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Порт подключения вручную (если mDNS не нашёл; без TLS — порт 5555)")
                        .font(.system(size: 11))
                        .foregroundColor(Palette.dim)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    TextField("5555", text: $model.port)
                        .keyboardType(.numberPad)
                        .font(.system(size: 17, weight: .semibold, design: .monospaced))
                        .foregroundColor(Palette.text)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 6)
                        .frame(width: 92, height: 40)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: "#0b1426")))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.cyan.opacity(0.35), lineWidth: 1))
                        .disabled(model.busy)
                }
                Spacer(minLength: 0)
            }
        }
        .pqCard()
    }

    // MARK: - статус

    private func statusPill(rootActive: Bool) -> some View {
        let text: String
        let dot: Color
        let fill: Color
        let edge: Color
        let fg: Color
        if model.busy {
            text = model.connected ? "Выполняется…" : "Подключение…"
            dot = Palette.cyan
            fill = Color(hex: "#0f2536")
            edge = Color(hex: "#1e4e6e")
            fg = Color(hex: "#a5f3fc")
        } else if model.connected && rootActive {
            text = "Шлем подключён  ·  ROOT активен"
            dot = Palette.green
            fill = Color(hex: "#0f2b26")
            edge = Color(hex: "#1c5c4d")
            fg = Color(hex: "#86efac")
        } else if model.connected {
            text = "Шлем подключён  ·  root не получен"
            dot = Palette.cyan
            fill = Color(hex: "#0f2536")
            edge = Color(hex: "#1e4e6e")
            fg = Color(hex: "#a5f3fc")
        } else {
            text = "Шлем не подключён"
            dot = Palette.muted
            fill = Color(hex: "#152135")
            edge = Color(hex: "#263956")
            fg = Color(hex: "#9fb3d1")
        }
        return HStack(spacing: 10) {
            Circle().fill(dot).frame(width: 12, height: 12)
            Text(text)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(fg)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
        .background(Capsule().fill(fill))
        .overlay(Capsule().stroke(edge, lineWidth: 1))
    }

    // MARK: - устройство

    private func deviceCard(rootActive: Bool, compatible: Bool, modelName: String, kernel: String,
                            build: String, boot: String, batt: String, enf: String, wlan: String) -> some View {
        let conn = model.connected
        let dash = "—"
        let rows: [(String, String, Color)] = [
            ("Модель", conn ? (modelName == "panther" ? "Meta Quest 3S (panther)" : (modelName.isEmpty ? dash : modelName)) : dash,
             conn ? (compatible ? Palette.green : Palette.amber) : Palette.dim),
            ("Ядро", conn && !kernel.isEmpty ? kernel : dash, conn ? Palette.text : Palette.dim),
            ("Сборка", conn && !build.isEmpty ? build : dash, conn ? Palette.text : Palette.dim),
            ("Boot ID", conn && !boot.isEmpty ? String(boot.prefix(8)) : dash, conn ? Palette.text : Palette.dim),
            ("Батарея", conn && !batt.isEmpty ? batt + "%" : dash, conn ? Palette.text : Palette.dim),
            ("SELinux", conn && !enf.isEmpty ? enf : dash, conn ? (enf == "Permissive" ? Palette.green : Palette.text) : Palette.dim),
            ("Канал", conn ? (model.secureConnected ? "TLS 1.3 (STLS)" : "TCP, без TLS") : dash,
             conn ? (model.secureConnected ? Palette.green : Palette.amber) : Palette.dim),
            ("Root", conn ? (rootActive ? "активен" : "не получен") : dash, conn ? (rootActive ? Palette.green : Color(hex: "#93a5c4")) : Palette.dim),
            ("Wi-Fi IP", conn && !wlan.isEmpty ? wlan : dash, conn && !wlan.isEmpty ? Palette.text : Palette.dim),
        ]
        return VStack(alignment: .leading, spacing: 0) {
            Text("Устройство")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Palette.muted)
                .padding(.bottom, 8)
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 0) {
                    Text(row.0)
                        .font(.system(size: 13))
                        .foregroundColor(Palette.muted)
                        .frame(width: 92, alignment: .leading)
                    Text(row.1)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(row.2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Spacer(minLength: 0)
                }
                .frame(height: 26)
            }
        }
        .pqCard()
    }

    // MARK: - обновления (ОС шлема и приложение)

    private var updatesSection: some View {
        let conn = model.connected
        let blocked = model.otaBlocked
        return VStack(alignment: .leading, spacing: 10) {
            Text("Обновления")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Palette.muted)
            HStack(spacing: 0) {
                Text("ОС шлема")
                    .font(.system(size: 13))
                    .foregroundColor(Palette.muted)
                    .frame(width: 92, alignment: .leading)
                Text(conn ? (blocked ? "заблокированы" : "включены") : "—")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(conn ? (blocked ? Palette.green : Palette.amber) : Palette.dim)
                Spacer(minLength: 0)
            }
            PQButton(
                title: blocked ? "Вернуть обновление ОС" : "Заблокировать обновление",
                color: blocked ? Color(hex: "#24344f") : Palette.amber,
                fg: blocked ? Color(hex: "#dbe6f7") : Color(hex: "#2b1e00"),
                enabled: conn && !model.busy
            ) {
                model.toggleOTAUpdates()
            }
            PQButton(
                title: "Проверить обновления",
                color: Color(hex: "#24344f"),
                fg: Color(hex: "#dbe6f7"),
                enabled: !model.busy
            ) {
                model.checkAppUpdate(manual: true)
            }
            Text("На iPhone загрузка новой версии — через GitHub (кнопка «Загрузить» откроет релиз).")
                .font(.system(size: 11))
                .foregroundColor(Palette.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
        .pqCard()
    }

    // MARK: - кнопка root

    private func rootSection(rootActive: Bool, compatible: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            PQButton(
                title: model.busy && model.connected ? "Выполняется…" : (rootActive ? "ROOT УЖЕ АКТИВЕН" : "ROOT NOW"),
                color: rootActive ? Color(hex: "#24344f") : Palette.green,
                fg: rootActive ? Color(hex: "#86efac") : Color(hex: "#03231f"),
                enabled: model.connected && compatible && !model.busy && !rootActive,
                height: 56
            ) {
                model.startRoot()
            }
            if model.connected && !compatible && !model.busy {
                Text("Версия шлема не поддерживается: нужны panther, сборка \(AppConst.deviceBuild) и ядро \(AppConst.deviceKernel). Кнопка ROOT отключена.")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Palette.amber)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Только Wi-Fi ADB · одна попытка на загрузку · до 15 минут, не блокируйте экран")
                    .font(.system(size: 11))
                    .foregroundColor(Palette.dim)
            }
        }
    }

    // MARK: - лог

    private var logCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Лог")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Palette.muted)
                Spacer()
                Button(action: { model.copyLog() }) {
                    Text("копировать")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Palette.cyan)
                }
                .buttonStyle(.plain)
            }
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(model.logs.enumerated()), id: \.offset) { idx, line in
                            Text(line.isEmpty ? " " : line)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(Color(hex: "#c9d8ee"))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                                .id(idx)
                        }
                    }
                    .padding(8)
                }
                .frame(height: 260)
                .background(Palette.logbg)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: "#1d2c46"), lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .onChange(of: model.logs.count) { newCount in
                    if newCount > 0 { proxy.scrollTo(newCount - 1, anchor: .bottom) }
                }
                .onAppear {
                    if !model.logs.isEmpty { proxy.scrollTo(model.logs.count - 1, anchor: .bottom) }
                }
            }
        }
        .pqCard()
    }
}
