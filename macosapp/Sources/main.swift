import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow?
    var model: AppModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        let model = AppModel()
        self.model = model

        let hosting = NSHostingView(rootView: ContentView(model: model))
        let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 960, height: 564),
                           styleMask: [.titled, .closable, .miniaturizable],
                           backing: .buffered, defer: false)
        win.title = "PryanikQuestROOT v\(AppConst.version) — Meta Quest 3S"
        win.isReleasedWhenClosed = false
        win.contentView = hosting
        win.setContentSize(NSSize(width: 960, height: 564))
        win.backgroundColor = NSColor(Palette.bg)
        win.center()
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.window = win
        model.start()

        if let i = args.firstIndex(of: "--shot"), i + 1 < args.count {
            let path = args[i + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) { [weak self] in
                self?.takeShot(path)
            }
        }
        if let i = args.firstIndex(of: "--quit-after"), i + 1 < args.count, let t = Double(args[i + 1]) {
            DispatchQueue.main.asyncAfter(deadline: .now() + t) { NSApp.terminate(nil) }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
        model?.stop()
    }

    private func takeShot(_ path: String) {
        defer { NSApp.terminate(nil) }
        guard let win = window, let v = win.contentView else { return }
        win.display()
        v.layoutSubtreeIfNeeded()
        let bounds = v.bounds
        guard let rep = v.bitmapImageRepForCachingDisplay(in: bounds) else { return }
        v.cacheDisplay(in: bounds, to: rep)
        if let data = rep.representation(using: .png, properties: [:]) {
            try? data.write(to: URL(fileURLWithPath: path))
        }
    }
}

let arguments = CommandLine.arguments
if arguments.contains("--self-test") {
    exit(runSelfTests())
}

// Служебный режим для проверки бэкенда без интерфейса:
//   PQ_ADB=/path/to/adb PryanikQuestROOT --runner-test usb|wifi [ip]
if let i = arguments.firstIndex(of: "--runner-test"), i + 1 < arguments.count {
    let mode = arguments[i + 1]
    let ip = (i + 2 < arguments.count && !arguments[i + 2].hasPrefix("--")) ? arguments[i + 2] : ""
    let payload = AppModel.locatePayload()
    let runner = RootRunner(adbPath: Adb.locate(), mode: mode, ip: ip, payloadDir: payload) { line in
        print(line)
        fflush(stdout)
    }
    exit(runner.run())
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
