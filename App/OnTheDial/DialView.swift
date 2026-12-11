import OnTheDialCore
import SwiftUI

struct DialView: View {
    @ObservedObject var dial: DialModel
    @Environment(\.colorScheme) private var scheme
    var layout: TargetLayout?
    var showsTarget: Bool
    var showsNeedle: Bool = true
    var enabled: Bool
    var revealCenter: Double?
    var debugReadout: Bool = false
    var teamColor: Color = Theme.amber

    var body: some View {
        VStack(spacing: 4) {
            dialBody
            if debugReadout {
                HStack(spacing: 12) {
                    if let revealCenter {
                        Text(String(format: "center %.4f", revealCenter))
                            .accessibilityIdentifier("centerReadout")
                    }
                    Text(String(format: "needle %.4f", dial.position))
                        .accessibilityIdentifier("needleReadout")
                }
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.secondary)
            }
        }
    }

    private var dialBody: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                Canvas { context, canvasSize in
                    draw(context: context, size: canvasSize)
                }
                if showsTarget, let layout {
                    bandLabels(layout: layout, size: size)
                }
            }
            .contentShape(Rectangle())
            .gesture(drag(in: size))
        }
        .aspectRatio(1.72, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Dial needle")
        .accessibilityValue(accessValue)
        .accessibilityIdentifier("dial")
        .accessibilityAdjustableAction { direction in
            guard enabled else { return }
            switch direction {
            case .increment: dial.nudge(steps: 1)
            case .decrement: dial.nudge(steps: -1)
            default: break
            }
        }
    }

    private var accessValue: String {
        if let revealCenter {
            return String(format: "needle=%.4f; center=%.4f; %@", dial.position, revealCenter, phrase)
        }
        return dial.voiceValue
    }

    private var phrase: String {
        if dial.position < 0.34 { return "Toward the left end" }
        if dial.position > 0.66 { return "Toward the right end" }
        return "Near the middle"
    }

    private func drag(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard enabled else { return }
                let next = DialLayout.position(
                    x: value.location.x,
                    y: value.location.y,
                    width: size.width,
                    height: size.height
                )
                dial.grab(next, at: Date().timeIntervalSinceReferenceDate)
            }
            .onEnded { _ in
                guard enabled else { return }
                dial.release()
            }
    }

    private func draw(context: GraphicsContext, size: CGSize) {
        let pivot = DialLayout.pivot(width: size.width, height: size.height)
        let center = CGPoint(x: pivot.x, y: pivot.y)
        let face = DialCover.color(dark: scheme == .dark)
        let cover = Color(red: face.r, green: face.g, blue: face.b)
        context.fill(facePath(size: size), with: .color(cover))
        let track = arc(from: 0, to: 1, size: size)
        context.stroke(track, with: .color(cover), style: StrokeStyle(lineWidth: 28, lineCap: .butt))
        var ticks = Path()
        for step in stride(from: 0.0, through: 1.0, by: 10.0 / 180.0) {
            let outer = point(step, size: size, scale: 1.0)
            let inner = point(step, size: size, scale: 0.90)
            ticks.move(to: outer)
            ticks.addLine(to: inner)
        }
        context.stroke(ticks, with: .color(Color.primary), lineWidth: 1.2)
        if showsTarget, let layout {
            for band in layout.visibleBands {
                let path = arc(from: band.lower, to: band.upper, size: size)
                context.stroke(
                    path,
                    with: .color(Theme.band(band.points)),
                    style: StrokeStyle(lineWidth: 22, lineCap: .butt)
                )
            }
        }
        if showsNeedle {
            let tip = point(dial.position, size: size, scale: 0.86)
            var needle = Path()
            needle.move(to: center)
            needle.addLine(to: tip)
            context.stroke(needle, with: .color(Theme.needle), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            let cap = Path(ellipseIn: CGRect(x: center.x - 9, y: center.y - 9, width: 18, height: 18))
            context.fill(cap, with: .color(Theme.needle))
            if enabled {
                let halo = Path(ellipseIn: CGRect(x: tip.x - 16, y: tip.y - 16, width: 32, height: 32))
                context.fill(halo, with: .color(teamColor.opacity(0.24)))
            }
            let knob = Path(ellipseIn: CGRect(x: tip.x - 7, y: tip.y - 7, width: 14, height: 14))
            context.fill(knob, with: .color(Color.white))
            context.stroke(knob, with: .color(Theme.needle), lineWidth: 3)
        }
    }

    private func facePath(size: CGSize) -> Path {
        var path = Path()
        let steps = 48
        let pivot = DialLayout.pivot(width: size.width, height: size.height)
        for index in 0...steps {
            let t = Double(index) / Double(steps)
            let raw = DialLayout.point(position: t, width: size.width, height: size.height)
            let x = pivot.x + (raw.x - pivot.x) * 1.08
            let y = pivot.y + (raw.y - pivot.y) * 1.08
            let point = CGPoint(x: x, y: y)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.addLine(to: CGPoint(x: pivot.x, y: pivot.y + 8))
        path.closeSubpath()
        return path
    }

    private func arc(from start: Double, to end: Double, size: CGSize) -> Path {
        var path = Path()
        let steps = max(8, Int(abs(end - start) * 64))
        for index in 0...steps {
            let t = start + (end - start) * Double(index) / Double(steps)
            let cg = point(t, size: size, scale: 1)
            if index == 0 { path.move(to: cg) } else { path.addLine(to: cg) }
        }
        return path
    }

    private func point(_ position: Double, size: CGSize, scale: Double) -> CGPoint {
        let pivot = DialLayout.pivot(width: size.width, height: size.height)
        let raw = DialLayout.point(position: position, width: size.width, height: size.height)
        let x = pivot.x + (raw.x - pivot.x) * scale
        let y = pivot.y + (raw.y - pivot.y) * scale
        return CGPoint(x: x, y: y)
    }

    private func bandLabels(layout: TargetLayout, size: CGSize) -> some View {
        ZStack {
            ForEach(Array(layout.visibleBands.enumerated()), id: \.offset) { _, band in
                if band.upper - band.lower >= 6.0 / 180.0 {
                    let mid = (band.lower + band.upper) / 2
                    let spot = point(mid, size: size, scale: 1.0)
                    Text("\(band.points)")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.bandInk(band.points))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Theme.band(band.points)))
                        .position(spot)
                }
            }
        }
        .allowsHitTesting(false)
    }
}
