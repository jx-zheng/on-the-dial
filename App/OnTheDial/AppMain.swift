import AppKit
import OnTheDialCore
import SwiftUI

enum AppHolder {
    static var model: GameModel?
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var heldWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        LaunchTrace.write("did-finish")
        NSApp.setActivationPolicy(.regular)
        if let appearance = Self.forcedAppearance() {
            NSApp.appearance = appearance
        }
        #if DEBUG || DEMO
        if Runtime.config.uitest || Runtime.config.demo {
            openTestWindow()
        }
        #endif
        DispatchQueue.main.async { [weak self] in
            self?.bringWindowsForward()
        }
    }

    #if DEBUG || DEMO
    private func openTestWindow() {
        guard let model = AppHolder.model else {
            LaunchTrace.write("no-model")
            return
        }
        let host = NSHostingController(
            rootView: RootView()
                .environmentObject(model)
                .preferredColorScheme(Self.scheme)
                .frame(minWidth: 720, minHeight: 520)
        )
        let window = NSWindow(contentViewController: host)
        window.title = "On the Dial"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.appearance = Self.forcedAppearance()
        if Runtime.config.demo, let screen = window.screen ?? NSScreen.main {
            window.setFrame(StageFrame.rect(on: screen), display: true)
        } else {
            window.setContentSize(NSSize(width: 1000, height: 680))
            window.center()
        }
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        heldWindow = window
        LaunchTrace.write("manual-window")
    }
    #endif

    func bringWindowsForward() {
        NSApp.activate(ignoringOtherApps: true)
        let windows = NSApp.windows.sorted { $0.frame.width < $1.frame.width }
        for window in windows {
            window.setIsVisible(true)
            window.orderFrontRegardless()
            window.makeKeyAndOrderFront(nil)
            fputs("onthedial-window \(Int(window.frame.width))x\(Int(window.frame.height))\n", stdout)
        }
        LaunchTrace.write("windows \(NSApp.windows.count)")
        if let appearance = Self.forcedAppearance() {
            for window in NSApp.windows {
                window.appearance = appearance
            }
        }
        #if DEBUG || DEMO
        if Runtime.config.uitest {
            VideoMark.write("started")
        }
        #endif
    }
}

extension AppDelegate {
    static func forcedAppearance() -> NSAppearance? {
        switch Runtime.config.appearance?.lowercased() {
        case "dark": return NSAppearance(named: .darkAqua)
        case "light": return NSAppearance(named: .aqua)
        default: return nil
        }
    }

    static var scheme: ColorScheme? {
        switch Runtime.config.appearance?.lowercased() {
        case "dark": return .dark
        case "light": return .light
        default: return nil
        }
    }
}

enum WindowShot {
    /// Asks the CI watcher to run `screencapture`. The app never captures the screen itself.
    static func save(_ name: String) {
        #if DEBUG || DEMO
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard FileManager.default.fileExists(atPath: "/tmp/onthedial-external-shots") else {
            fputs("DEMO capture-skipped \(trimmed)\n", stdout)
            fflush(stdout)
            return
        }
        guard let window = NSApp.windows.first(where: { $0.title == "On the Dial" && $0.frame.width > 200 }) else {
            fputs("DEMO no-window\n", stdout)
            fflush(stdout)
            return
        }
        let pointer = (try? String(contentsOfFile: "/tmp/onthedial-shots", encoding: .utf8)) ?? ""
        let directory = pointer.trimmingCharacters(in: .whitespacesAndNewlines)
        let folder = URL(fileURLWithPath: directory.isEmpty ? "/tmp/onthedial-screenshots" : directory, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(trimmed + ".png")
        try? FileManager.default.removeItem(at: url)
        let wantsSheet = trimmed.contains("history") || trimmed.contains("how-to")
        let sheet = wantsSheet ? sheetWindow(besides: window) : nil
        let target = sheet ?? window
        if !wantsSheet, let png = renderRetina(window), png.count > 1000 {
            try? png.write(to: url)
            fputs("DEMO capture \(url.lastPathComponent) \(png.count) retina\n", stdout)
            fflush(stdout)
            return
        }
        let primary = NSScreen.screens.first { $0.frame.origin == .zero } ?? window.screen ?? NSScreen.main
        let rect = target.frame
        let originY = (primary?.frame.height ?? rect.maxY) - rect.origin.y - rect.height
        let body = """
        \(trimmed)
        \(target.windowNumber)
        \(Int(rect.origin.x.rounded())),\(Int(originY.rounded())),\(Int(rect.width.rounded())),\(Int(rect.height.rounded()))
        \(url.path)
        \(wantsSheet ? "sheet" : "window")

        """
        let partial = URL(fileURLWithPath: "/tmp/onthedial-shot-request.partial")
        let request = URL(fileURLWithPath: "/tmp/onthedial-shot-request")
        try? body.write(to: partial, atomically: true, encoding: .utf8)
        try? FileManager.default.removeItem(at: request)
        try? FileManager.default.moveItem(at: partial, to: request)
        let deadline = Date().addingTimeInterval(3)
        while Date() < deadline {
            if let data = try? Data(contentsOf: url), data.count > 1000 {
                fputs("DEMO capture \(url.lastPathComponent) \(data.count)\n", stdout)
                fflush(stdout)
                try? FileManager.default.removeItem(at: request)
                return
            }
            Thread.sleep(forTimeInterval: 0.05)
        }
        fputs("DEMO capture-timeout \(trimmed)\n", stdout)
        fflush(stdout)
        #endif
    }

    #if DEBUG || DEMO
    /// Draws the real window at 2x into a bitmap. This is the view, not a scaled-up screenshot.
    /// A blank or chrome-only result returns nil so the external capture is used instead.
    private static func renderRetina(_ window: NSWindow) -> Data? {
        guard let frameView = window.contentView?.superview else { return nil }
        window.layoutIfNeeded()
        frameView.layoutSubtreeIfNeeded()
        let bounds = frameView.bounds
        let scale: CGFloat = 2
        let wide = Int((bounds.width * scale).rounded())
        let high = Int((bounds.height * scale).rounded())
        guard wide >= 1600, high >= 900 else { return nil }
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: wide,
            pixelsHigh: high,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: wide * 4,
            bitsPerPixel: 32
        ) else { return nil }
        rep.size = bounds.size
        frameView.cacheDisplay(in: bounds, to: rep)
        guard let raw = rep.bitmapData else { return nil }
        let count = rep.bytesPerRow * high
        var reds = 0
        var spread = 0
        var minL = 255
        var maxL = 0
        var index = 0
        while index + 3 < count {
            let c0 = Int(raw[index])
            let c1 = Int(raw[index + 1])
            let c2 = Int(raw[index + 2])
            let luma = (c0 * 3 + c1 * 6 + c2) / 10
            minL = min(minL, luma)
            maxL = max(maxL, luma)
            let redFirst = c0 > 140 && c0 > c1 + 40 && c0 > c2 + 40
            let redLast = c2 > 140 && c2 > c0 + 40 && c2 > c1 + 40
            if redFirst || redLast { reds += 1 }
            index += 16 * 4
        }
        spread = maxL - minL
        guard reds > 8, spread > 40 else { return nil }
        return rep.representation(using: .png, properties: [:])
    }

    private static func sheetWindow(besides window: NSWindow) -> NSWindow? {
        if let sheet = window.attachedSheet, sheet.isVisible, sheet.frame.width > 80 {
            return sheet
        }
        return NSApp.windows.first { other in
            other.windowNumber != window.windowNumber && other.isVisible && other.frame.width > 200 && other.frame.height > 160
        }
    }
    #endif
}

enum VideoMark {
    static func write(_ name: String) {
        #if DEBUG || DEMO
        let pointer = URL(fileURLWithPath: "/tmp/onthedial-marks")
        let raw = (try? String(contentsOf: pointer, encoding: .utf8)) ?? ""
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let folder = URL(fileURLWithPath: trimmed.isEmpty ? "/tmp/onthedial-markdir" : trimmed, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(name)
        try? "\(Date().timeIntervalSince1970)\n".write(to: url, atomically: true, encoding: .utf8)
        #endif
    }
}

enum LaunchTrace {
    static func write(_ line: String) {
        #if DEBUG || DEMO
        let url = URL(fileURLWithPath: "/tmp/onthedial-launch.txt")
        let existing = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        try? (existing + line + "\n").write(to: url, atomically: true, encoding: .utf8)
        #endif
    }
}

@main
enum MainEntry {
    static func main() {
        LaunchTrace.write("main")
        let config = LaunchConfig.parse()
        Runtime.config = config
        if config.selfTest {
            if let problem = BuiltInSelfTest.run() {
                fputs("SELFTEST FAIL: \(problem)\n", stderr)
                exit(1)
            }
            fputs("SELFTEST OK\n", stdout)
            exit(0)
        }
        if let directory = config.snapshotDir {
            _ = NSApplication.shared
            Snapshotter.render(to: directory)
            exit(0)
        }
        OnTheDialApp.main()
    }
}

struct OnTheDialApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model: GameModel

    init() {
        LaunchTrace.write("app-init")
        let created = GameModel.makeFromLaunch()
        AppHolder.model = created
        _model = StateObject(wrappedValue: created)
        LaunchTrace.write("app-ready")
    }

    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG || DEMO
                if Runtime.config.uitest || Runtime.config.demo {
                    Color.clear.frame(width: 20, height: 20)
                } else {
                    RootView()
                        .environmentObject(model)
                        .frame(minWidth: 720, minHeight: 520)
                }
                #else
                RootView()
                    .environmentObject(model)
                    .frame(minWidth: 720, minHeight: 520)
                #endif
            }
            .preferredColorScheme(forcedScheme)
            .onAppear {
                LaunchTrace.write("appear")
                #if DEBUG || DEMO
                if !Runtime.config.uitest {
                    model.startInteraction()
                    delegate.bringWindowsForward()
                }
                #else
                model.startInteraction()
                delegate.bringWindowsForward()
                #endif
            }
        }
        .defaultSize(width: 1100, height: 720)
        .commands { DialCommands() }
    }

    private var forcedScheme: ColorScheme? {
        switch Runtime.config.appearance?.lowercased() {
        case "dark": return .dark
        case "light": return .light
        default: return nil
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var model: GameModel

    var body: some View {
        ZStack {
            LiveBackdrop(model: model, dial: model.dial)
            VStack(spacing: 16) {
                if model.phase == .setup {
                    SetupView(model: model)
                } else {
                    PlayView(model: model, dial: model.dial)
                    FooterBar(model: model)
                }
            }
            .padding(22)
            #if DEBUG || DEMO
            if Runtime.config.uitest {
                UITestCaptureStrip()
            }
            #endif
            if let winner = model.engine.state.winner {
                WinOverlay(
                    name: model.engine.state.name(winner),
                    color: model.teamColor(winner),
                    reduceMotion: model.reduceMotion
                )
                .allowsHitTesting(false)
            }
            WindowFitter()
                .frame(width: 0, height: 0)
        }
        .onAppear {
            model.startInteraction()
            #if DEBUG || DEMO
            if Runtime.config.demo {
                DemoDriver.start(model)
            }
            #endif
        }
        .focusedSceneValue(\.gameModel, model)
        .sheet(isPresented: $model.showHowTo) {
            HowToView { model.showHowTo = false }
                .frame(minWidth: 640, minHeight: 520)
        }
        .sheet(isPresented: $model.showHistory) {
            HistoryView(
                entries: model.engine.state.history,
                names: model.engine.state.teamNames
            ) { model.showHistory = false }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            model.save()
        }
    }
}

struct DialCommands: Commands {
    @FocusedValue(\.gameModel) private var model

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About On the Dial") {
                NSApp.orderFrontStandardAboutPanel(options: [
                    .applicationName: "On the Dial",
                    .applicationVersion: "1.0"
                ])
            }
        }
        CommandGroup(replacing: .newItem) {
            Button("New Game") { model?.newGame() }
                .keyboardShortcut("n", modifiers: .command)
        }
        CommandGroup(replacing: .undoRedo) {
            Button("Undo") { model?.undo() }
                .keyboardShortcut("z", modifiers: .command)
                .disabled(model?.canUndo != true)
        }
        CommandMenu("Dial") {
            Button("Show or Hide Target") { model?.toggleCover() }
                .keyboardShortcut("r", modifiers: .command)
            Button("Skip Topic") { model?.skipTopic() }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(model?.canSkipTopic != true)
            Button("Lock In") { model?.lockIn() }
                .keyboardShortcut(.return, modifiers: .command)
            Button("Call Left") { model?.call(.left) }
                .keyboardShortcut(.leftArrow, modifiers: [.command, .shift])
            Button("Call Right") { model?.call(.right) }
                .keyboardShortcut(.rightArrow, modifiers: [.command, .shift])
            Divider()
            Button(model?.muted == true ? "Unmute" : "Mute") { model?.toggleMute() }
                .keyboardShortcut("m", modifiers: .command)
            Button(model?.engine.state.spicyEnabled == true ? "Spicy Pack On" : "Spicy Pack Off") {
                let on = model?.engine.state.spicyEnabled == true
                model?.setSpicy(!on)
            }
            .disabled(model?.phase != .setup)
        }
        CommandGroup(after: .windowArrangement) {
            Button("Enter Full Screen") {
                NSApp.keyWindow?.toggleFullScreen(nil)
            }
            .keyboardShortcut("f", modifiers: [.command, .control])
        }
        CommandGroup(replacing: .help) {
            Button("How to Play") { model?.showHowTo = true }
                .keyboardShortcut("/", modifiers: [.command, .shift])
        }
    }
}
