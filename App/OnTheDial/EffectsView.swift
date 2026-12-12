import Foundation
import OnTheDialCore
import SwiftUI

struct FireworksCanvas: View {
    var teamColor: Color
    var reduceMotion: Bool

    @State private var startDate = Date()
    @State private var paused = false

    private struct Shell {
        var launchTime: Double
        var burstTime: Double
        var startX: Double
        var apexX: Double
        var apexY: Double
        var radius: Double
        var sparkCount: Int
        var paletteIndex: Int
        var seed: UInt64
    }

    private static let shells: [Shell] = [
        Shell(launchTime: 0.72, burstTime: 0.98, startX: 0.50, apexX: 0.50, apexY: 0.28, radius: 195, sparkCount: 44, paletteIndex: 0, seed: 101),
        Shell(launchTime: 0.96, burstTime: 1.22, startX: 0.24, apexX: 0.22, apexY: 0.34, radius: 165, sparkCount: 36, paletteIndex: 1, seed: 203),
        Shell(launchTime: 1.36, burstTime: 1.62, startX: 0.76, apexX: 0.78, apexY: 0.32, radius: 170, sparkCount: 38, paletteIndex: 2, seed: 307),
        Shell(launchTime: 1.78, burstTime: 2.05, startX: 0.36, apexX: 0.34, apexY: 0.22, radius: 205, sparkCount: 46, paletteIndex: 0, seed: 409),
        Shell(launchTime: 2.18, burstTime: 2.48, startX: 0.66, apexX: 0.68, apexY: 0.24, radius: 185, sparkCount: 42, paletteIndex: 3, seed: 521),
        Shell(launchTime: 2.60, burstTime: 2.92, startX: 0.48, apexX: 0.52, apexY: 0.30, radius: 215, sparkCount: 48, paletteIndex: 1, seed: 631),
    ]

    var body: some View {
        Group {
            if reduceMotion {
                Canvas { context, size in
                    draw(elapsed: 1.68, in: context, size: size)
                }
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: paused)) { timeline in
                    Canvas { context, size in
                        let elapsed = max(0, timeline.date.timeIntervalSince(startDate))
                        draw(elapsed: elapsed, in: context, size: size)
                    }
                }
            }
        }
        .task {
            guard !reduceMotion else {
                paused = true
                return
            }
            startDate = Date()
            paused = false
            try? await Task.sleep(for: .seconds(4.8))
            guard !Task.isCancelled else { return }
            paused = true
        }
        .allowsHitTesting(false)
    }

    private func palette(for index: Int) -> [Color] {
        switch index % 4 {
        case 0:
            return [Theme.gold, Color(red: 1.0, green: 0.95, blue: 0.78), teamColor]
        case 1:
            return [teamColor, Color(red: 1.0, green: 0.94, blue: 0.80), Theme.gold]
        case 2:
            return [Theme.teal, Theme.gold, Color(red: 0.95, green: 0.98, blue: 1.0)]
        default:
            return [Theme.clay, Theme.gold, teamColor]
        }
    }

    private func draw(elapsed: Double, in context: GraphicsContext, size: CGSize) {
        let width = Double(size.width)
        let height = Double(size.height)

        for shell in Self.shells {
            let colors = palette(for: shell.paletteIndex)
            if elapsed >= shell.launchTime && elapsed < shell.burstTime {
                let p = (elapsed - shell.launchTime) / max(0.05, shell.burstTime - shell.launchTime)
                let eased = 1.0 - pow(1.0 - p, 2.2)
                let x = (shell.startX + (shell.apexX - shell.startX) * eased) * width
                let y = (0.98 + (shell.apexY - 0.98) * eased) * height
                let tailY = min(height, y + 36.0 * (1.0 - p * 0.4))
                var trail = Path()
                trail.move(to: CGPoint(x: x, y: y))
                trail.addLine(to: CGPoint(x: x + (shell.startX - shell.apexX) * 28.0, y: tailY))
                context.stroke(trail, with: .color(Theme.gold.opacity(0.65)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                let head = Path(ellipseIn: CGRect(x: x - 3.5, y: y - 3.5, width: 7, height: 7))
                context.fill(head, with: .color(Color.white.opacity(0.95)))
            }

            let age = elapsed - shell.burstTime
            guard age >= 0 && age < 1.95 else { continue }
            let life = age / 1.95
            let flashFade = max(0.0, 1.0 - age / 0.24)
            let cx = shell.apexX * width
            let cy = shell.apexY * height

            if flashFade > 0 {
                let r = 14.0 + age * 120.0
                let glow = Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
                context.fill(glow, with: .color(colors[0].opacity(flashFade * 0.26)))
            }

            let drag = (1.0 - exp(-2.3 * age)) / 2.3
            let gravity = 58.0 * age * age
            let alpha = pow(max(0.0, 1.0 - life), 1.35)

            for i in 0..<shell.sparkCount {
                let h = hash(shell.seed &+ UInt64(i))
                let baseAngle = (Double(i) / Double(shell.sparkCount)) * 2.0 * .pi
                let angleJitter = (unit(h) - 0.5) * 0.14
                let angle = baseAngle + angleJitter
                let speed = shell.radius * (0.45 + 0.65 * unit(h >> 12))
                let px = cx + cos(angle) * speed * drag
                let py = cy + sin(angle) * speed * drag + gravity
                let tailAge = max(0.0, age - 0.045)
                let tailDrag = max(0.0, (1.0 - exp(-2.3 * tailAge)) / 2.3)
                let tailGrav = 58.0 * tailAge * tailAge
                let tx = cx + cos(angle) * speed * tailDrag
                let ty = cy + sin(angle) * speed * tailDrag + tailGrav

                let sparkle = i % 3 == 0 ? (0.72 + 0.28 * sin(age * 28.0 + Double(i))) : 1.0
                let sparkColor = colors[i % colors.count]
                let sparkAlpha = alpha * sparkle

                var streak = Path()
                streak.move(to: CGPoint(x: tx, y: ty))
                streak.addLine(to: CGPoint(x: px, y: py))
                context.stroke(streak, with: .color(sparkColor.opacity(sparkAlpha * 0.72)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))

                let radius = (i % 4 == 0 ? 3.2 : 2.3) * (1.0 - life * 0.45)
                let dot = Path(ellipseIn: CGRect(x: px - radius, y: py - radius, width: radius * 2, height: radius * 2))
                context.fill(dot, with: .color(sparkColor.opacity(sparkAlpha)))
            }
        }
    }

    private func hash(_ x: UInt64) -> UInt64 {
        var z = x &+ 0x9e3779b97f4a7c15
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }

    private func unit(_ x: UInt64) -> Double {
        Double(x & 0xFFFF) / 65535.0
    }
}

struct RevealBurstView: View {
    var serial: Int
    var points: Int
    var needlePosition: Double
    var teamColor: Color
    var reduceMotion: Bool

    @State private var startDate = Date()
    @State private var paused = true

    var body: some View {
        Group {
            if serial > 0 && !reduceMotion && !paused {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: paused)) { timeline in
                    Canvas { context, size in
                        let elapsed = max(0, timeline.date.timeIntervalSince(startDate))
                        draw(elapsed: elapsed, in: context, size: size)
                    }
                }
            }
        }
        .task(id: serial) {
            guard serial > 0, !reduceMotion else {
                paused = true
                return
            }
            startDate = Date()
            paused = false
            try? await Task.sleep(for: .seconds(1.55))
            guard !Task.isCancelled else { return }
            paused = true
        }
        .allowsHitTesting(false)
    }

    private func draw(elapsed: Double, in context: GraphicsContext, size: CGSize) {
        let width = Double(size.width)
        let height = Double(size.height)
        let origin = DialLayout.pivot(width: width, height: height)
        let rawTip = DialLayout.point(position: needlePosition, width: width, height: height)
        let tip = (
            x: origin.x + (rawTip.x - origin.x) * 0.86,
            y: origin.y + (rawTip.y - origin.y) * 0.86
        )

        if points == 0 {
            let duration = 0.72
            guard elapsed < duration else { return }
            let p = elapsed / duration
            let fade = 1.0 - p
            let r = 14.0 + p * 46.0
            let puff = Path(ellipseIn: CGRect(x: tip.x - r, y: tip.y - r + p * 14.0, width: r * 2, height: r * 2))
            context.stroke(puff, with: .color(Color.secondary.opacity(fade * 0.42)), lineWidth: 2.5)
            return
        }

        let duration = points >= 4 ? 1.45 : (points == 3 ? 1.15 : 0.88)
        guard elapsed < duration else { return }
        let p = elapsed / duration
        let fade = pow(1.0 - p, 1.3)

        let ringRadius = 18.0 + p * (points >= 4 ? 165.0 : (points == 3 ? 120.0 : 88.0))
        let ringColor: Color = points >= 4 ? Theme.gold : (points == 3 ? Theme.teal : teamColor)
        let ring = Path(ellipseIn: CGRect(x: tip.x - ringRadius, y: tip.y - ringRadius, width: ringRadius * 2, height: ringRadius * 2))
        context.stroke(ring, with: .color(ringColor.opacity(fade * 0.55)), lineWidth: points >= 4 ? 3.5 : 2.5)

        if points >= 4, elapsed > 0.08 {
            let p2 = (elapsed - 0.08) / (duration - 0.08)
            let r2 = 12.0 + p2 * 130.0
            let innerRing = Path(ellipseIn: CGRect(x: origin.x - r2, y: origin.y - r2, width: r2 * 2, height: r2 * 2))
            context.stroke(innerRing, with: .color(teamColor.opacity(pow(1.0 - p2, 1.4) * 0.42)), lineWidth: 3.0)
        }

        let count = points >= 4 ? 34 : (points == 3 ? 22 : 12)
        let spread = points >= 4 ? 155.0 : (points == 3 ? 105.0 : 68.0)
        let palette: [Color] = points >= 4
            ? [Theme.gold, Color.white, teamColor]
            : (points == 3 ? [Theme.teal, Theme.gold, teamColor] : [teamColor, Theme.clay])

        for i in 0..<count {
            let theta = (Double(i) / Double(count)) * 2.0 * .pi + (points >= 4 ? 0.15 : 0.0)
            let reach = spread * (0.55 + 0.45 * Double((i * 7) % 5) / 4.0) * (1.0 - exp(-3.0 * elapsed))
            let px = tip.x + cos(theta) * reach
            let py = tip.y + sin(theta) * reach + 24.0 * elapsed * elapsed
            let dotR = (points >= 4 ? 3.4 : 2.6) * (1.0 - p * 0.45)
            let dot = Path(ellipseIn: CGRect(x: px - dotR, y: py - dotR, width: dotR * 2, height: dotR * 2))
            context.fill(dot, with: .color(palette[i % palette.count].opacity(fade)))
        }
    }
}

struct ShakeEffect: GeometryEffect {
    var amount: CGFloat = 10
    var shakesPerUnit: Int = 3
    var animatableData: CGFloat

    func effectValue(size _: CGSize) -> ProjectionTransform {
        let raw = Double(animatableData)
        let local = raw - floor(raw)
        let envelope = sin(local * .pi)
        let translation = Double(amount) * sin(local * .pi * Double(shakesPerUnit * 2)) * envelope
        return ProjectionTransform(CGAffineTransform(translationX: CGFloat(translation), y: 0))
    }
}
