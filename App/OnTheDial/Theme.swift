import AppKit
import OnTheDialCore
import SwiftUI

enum Theme {
    static let amber = Color(red: 0.90, green: 0.46, blue: 0.16)
    static let violet = Color(red: 0.47, green: 0.36, blue: 0.84)
    static let gold = Color(red: 0.93, green: 0.74, blue: 0.22)
    static let teal = Color(red: 0.16, green: 0.58, blue: 0.54)
    static let clay = Color(red: 0.73, green: 0.38, blue: 0.30)
    static let needle = Color(red: 0.78, green: 0.18, blue: 0.16)

    static func team(_ id: TeamID) -> Color {
        id == .amber ? amber : violet
    }

    static func band(_ points: Int) -> Color {
        switch points {
        case 4: return gold
        case 3: return teal
        default: return clay
        }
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
            let visible = screen.visibleFrame
            let width = Runtime.config.uitest ? visible.width - 12 : min(1100, max(720, visible.width - 48))
            let height = Runtime.config.uitest ? visible.height - 12 : min(720, max(520, visible.height - 48))
            let size = NSSize(width: width, height: height)
            let origin = NSPoint(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2)
            window.setFrame(NSRect(origin: origin, size: size), display: true)
            window.orderFrontRegardless()
            window.makeKeyAndOrderFront(nil)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}
