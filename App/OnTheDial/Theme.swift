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

    static func color(_ swatch: TeamColor) -> Color {
        let rgb = swatch.rgb
        return Color(red: rgb.r, green: rgb.g, blue: rgb.b)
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

enum BackdropMood: Equatable {
    case neutral
    case bullseye
    case miss
    case victory
}

struct Backdrop: View {
    @Environment(\.colorScheme) private var scheme
    var activeColor: Color? = nil
    var needlePosition: Double = 0.5
    var mood: BackdropMood = .neutral
    var reduceMotion: Bool = false

    var body: some View {
        let dark = scheme == .dark

        ZStack {
            LinearGradient(
                colors: dark
                    ? [Color(red: 0.07, green: 0.08, blue: 0.12), Color(red: 0.15, green: 0.11, blue: 0.18)]
                    : [Color(red: 0.97, green: 0.95, blue: 0.91), Color(red: 0.89, green: 0.93, blue: 0.95)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            FluidGlow(
                position: needlePosition,
                activeColor: activeColor,
                mood: mood,
                dark: dark
            )
            .animation(reduceMotion ? nil : .interactiveSpring(response: 0.18, dampingFraction: 0.86), value: needlePosition)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.40), value: mood)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.40), value: activeColor)
        }
        .ignoresSafeArea()
    }
}

private struct FluidGlow: View, Animatable {
    var position: Double
    var activeColor: Color?
    var mood: BackdropMood
    var dark: Bool

    var animatableData: Double {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        let t = min(1.0, max(0.0, position))
        let glowX = 0.14 + 0.72 * t
        let glowY = 0.60 - 0.18 * sin(Double.pi * t)
        let driftX = 0.84 - 0.68 * t
        let driftY = 0.20 + 0.10 * cos(Double.pi * t)
        let goldY = max(0.24, glowY - 0.08)
        let primaryOpacity: Double = switch mood {
        case .neutral: dark ? 0.24 : 0.18
        case .bullseye: dark ? 0.28 : 0.22
        case .miss: dark ? 0.11 : 0.08
        case .victory: dark ? 0.34 : 0.25
        }
        let secondaryOpacity: Double = switch mood {
        case .neutral: dark ? 0.09 : 0.06
        case .bullseye: dark ? 0.11 : 0.08
        case .miss: dark ? 0.04 : 0.03
        case .victory: dark ? 0.14 : 0.10
        }
        let endRadius: CGFloat = mood == .victory ? 680 : 560

        ZStack {
            if let activeColor {
                RadialGradient(
                    colors: [
                        activeColor.opacity(primaryOpacity),
                        activeColor.opacity(secondaryOpacity),
                        Color.clear
                    ],
                    center: UnitPoint(x: CGFloat(glowX), y: CGFloat(glowY)),
                    startRadius: 20,
                    endRadius: endRadius
                )
                RadialGradient(
                    colors: [
                        activeColor.opacity(secondaryOpacity * 0.9),
                        Color.clear
                    ],
                    center: UnitPoint(x: CGFloat(driftX), y: CGFloat(driftY)),
                    startRadius: 10,
                    endRadius: 420
                )
            }
            if mood == .bullseye || mood == .victory {
                RadialGradient(
                    colors: [
                        Theme.gold.opacity(dark ? 0.22 : 0.18),
                        Color.clear
                    ],
                    center: UnitPoint(x: CGFloat(glowX), y: CGFloat(goldY)),
                    startRadius: 16,
                    endRadius: mood == .victory ? 520 : 380
                )
            } else if mood == .miss {
                LinearGradient(
                    colors: [
                        Color(red: 0.24, green: 0.29, blue: 0.38).opacity(dark ? 0.18 : 0.12),
                        Color.clear
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
    }
}

struct LiveBackdrop: View {
    @ObservedObject var model: GameModel
    @ObservedObject var dial: DialModel

    var body: some View {
        let state = model.engine.state
        let position: Double = switch state.phase {
        case .teamGuess, .opponentCall, .reveal, .gameOver:
            dial.position
        default:
            0.5
        }
        let mood: BackdropMood = {
            if state.winner != nil { return .victory }
            if state.phase == .reveal, let points = state.round?.points {
                if points.active >= 4 { return .bullseye }
                if points.active == 0 { return .miss }
            }
            return .neutral
        }()
        Backdrop(
            activeColor: model.activeGlowColor,
            needlePosition: position,
            mood: mood,
            reduceMotion: model.reduceMotion
        )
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
