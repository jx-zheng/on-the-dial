import AppKit
import OnTheDialCore
import SwiftUI

enum Theme {
    static let amber = Color(red: 0.90, green: 0.46, blue: 0.16)
    static let violet = Color(red: 0.47, green: 0.36, blue: 0.84)
    static let gold = Color(red: BandInk.fill4.r, green: BandInk.fill4.g, blue: BandInk.fill4.b)
    static let teal = Color(red: BandInk.fill3.r, green: BandInk.fill3.g, blue: BandInk.fill3.b)
    static let clay = Color(red: BandInk.fill2.r, green: BandInk.fill2.g, blue: BandInk.fill2.b)
    static let needle = Color(red: 0.78, green: 0.18, blue: 0.16)

    static func team(_ id: TeamID) -> Color {
        id == .amber ? amber : violet
    }

    static func band(_ points: Int) -> Color {
        let fill = BandInk.fill(for: points)
        return Color(red: fill.r, green: fill.g, blue: fill.b)
    }

    static func bandInk(_ points: Int) -> Color {
        let ink = BandInk.ink(for: points)
        return Color(red: ink.r, green: ink.g, blue: ink.b)
    }
}

enum StageFrame {
    /// One size for both appearances, so light and dark captures match.
    static func rect(on screen: NSScreen) -> NSRect {
        let visible = screen.visibleFrame
        let scale = max(screen.backingScaleFactor, 1)
        // About 2200 device pixels wide when the display is retina. On a 1x
        // display the window stays inside the visible frame.
        let width = min(floor(visible.width) - 8, floor(2200 / scale))
        let height = min(floor(visible.height) - 8, floor(1400 / scale))
        return NSRect(
            x: floor(visible.midX - width / 2),
            y: floor(visible.midY - height / 2),
            width: width,
            height: height
        )
    }
}

struct Backdrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        LinearGradient(
            colors: scheme == .dark
                ? [Color(red: 0.07, green: 0.08, blue: 0.12), Color(red: 0.15, green: 0.11, blue: 0.18)]
                : [Color(red: 0.97, green: 0.95, blue: 0.91), Color(red: 0.89, green: 0.93, blue: 0.95)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

struct WindowFitter: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.title = "On the Dial"
            guard let screen = window.screen ?? NSScreen.main else { return }
            let frame = Self.frame(on: screen)
            window.setFrame(frame, display: true)
            window.orderFrontRegardless()
            window.makeKeyAndOrderFront(nil)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    private static func frame(on screen: NSScreen) -> NSRect {
        #if DEBUG || DEMO
        if Runtime.config.demo {
            return StageFrame.rect(on: screen)
        }
        if Runtime.config.uitest {
            let visible = screen.visibleFrame
            let size = NSSize(width: visible.width - 12, height: visible.height - 12)
            let origin = NSPoint(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2)
            return NSRect(origin: origin, size: size)
        }
        #endif
        let visible = screen.visibleFrame
        let size = NSSize(
            width: min(1100, max(720, visible.width - 48)),
            height: min(720, max(520, visible.height - 48))
        )
        let origin = NSPoint(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2)
        return NSRect(origin: origin, size: size)
    }
}
