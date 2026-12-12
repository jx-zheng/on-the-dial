#if DEBUG || DEMO
import AppKit
import Foundation
import OnTheDialCore

enum DemoBuildToken {
    /// Distinct literal so CI can prove a Release binary does not contain the demo.
    static let marker = "ONTDEMO_BUILD --demo --uitest nudgeLeft"
}

/// Plays a full match on the real window. Used by the screen recording, which
/// launches the app normally so the XCUITest overlay never appears.
@MainActor
final class DemoDriver {
    private static var started = false
    private let model: GameModel

    static func start(_ model: GameModel) {
        guard !started else { return }
        started = true
        fputs(DemoBuildToken.marker + "\n", stdout)
        fflush(stdout)
        let driver = DemoDriver(model: model)
        Task { @MainActor in
            await driver.run()
        }
    }

    init(model: GameModel) {
        self.model = model
    }

    private func run() async {
        applyFrame()
        await dwell(0.6)
        applyFrame()
        log("started")
        VideoMark.write("started")

        await dwell(0.6)
        model.setupStep = .teams
        await dwell(0.4)
        await type(into: \.nameAmber, "Comets")
        await dwell(0.45)
        await type(into: \.nameViolet, "Meteors")
        model.focusAmberField = true
        await dwell(0.5)
        shot("setup-focused")
        model.focusAmberField = false
        await dwell(1.2)
        model.setupStep = .rules
        await dwell(2.5)
        shot("setup")
        await dwell(1.2)

        model.engine.moveToFront(left: "Hot")
        model.startGame()
        await dwell(2.2)
        shot("look-away")
        await round(clue: "Tuesday soup", aim: .miss, shots: [.psychic, .guess, .call, .score])
        model.showHistory = true
        await dwell(0.7)
        await waitForSheet()
        shot("history")
        await dwell(2.6)
        model.showHistory = false
        await dwell(0.45)
        model.showHowTo = true
        await dwell(0.7)
        await waitForSheet()
        shot("how-to")
        await dwell(2.8)
        model.showHowTo = false
        await dwell(0.5)
        model.continueRound()

        await round(clue: "One ladybug", aim: .bullseye, shots: [])
        model.continueRound()

        await round(clue: "A creaky stair", aim: .bullseye, shots: [.catchUp])
        model.continueRound()

        await round(clue: "Cool letter bead", aim: .bullseye, shots: [])
        model.continueRound()

        await round(clue: "Hot granite", aim: .bullseye, shots: [.win])
        await edgeReveal()
        await dwell(6.5)
        log("finished scores \(model.engine.score(.amber))-\(model.engine.score(.violet))")
        VideoMark.write("finished")
        await dwell(0.35)
        exit(0)
    }

    private enum Aim { case miss, bullseye }
    private enum Shot { case psychic, guess, call, score, catchUp, win }

    private func round(clue: String, aim: Aim, shots: [Shot]) async {
        await dwell(2.5)
        model.showTarget()
        await dwell(0.35)
        model.setClue(clue)
        await dwell(3.4)
        if shots.contains(.psychic) { shot("psychic-reveal") }
        await dwell(0.7)
        model.hideTarget()
        await dwell(0.45)
        guard let layout = model.engine.state.round?.layout else {
            fail("missing layout")
            return
        }
        let target = aim == .bullseye ? layout.center : outside(layout.center)
        await land(on: target, want: aim, layout: layout)
        if shots.contains(.guess) { shot("team-guessing") }
        await dwell(0.9)
        model.lockIn()
        await dwell(2.0)
        if shots.contains(.call) { shot("opponent-call") }
        let needle = model.dial.position
        let side = Scoring.correctSide(needle: needle, center: layout.center) ?? .left
        model.call(side)
        await dwell(2.6)
        if shots.contains(.score) { shot("reveal-score") }
        if shots.contains(.catchUp) {
            await dwell(0.4)
            shot("catch-up")
            await dwell(2.4)
        }
        if shots.contains(.win) {
            await dwell(0.5)
            shot("win")
        }
        await dwell(1.2)
    }

    /// One extra reveal with the 4 band on the left rim. It does not change the match above.
    private func edgeReveal() async {
        model.newGame()
        await dwell(0.35)
        model.engine.pinnedCenter = 0
        model.startGame()
        await dwell(0.45)
        model.showTarget()
        model.setClue("On the rim")
        await dwell(0.7)
        model.hideTarget()
        model.dial.setImmediate(0)
        await dwell(0.35)
        model.lockIn()
        await dwell(0.45)
        model.call(.right)
        await dwell(0.9)
        shot("edge-reveal")
        await dwell(0.5)
    }

    private func outside(_ center: Double) -> Double {
        if center + 0.46 <= 0.98 { return min(0.98, center + 0.46) }
        return max(0.02, center - 0.46)
    }

    /// A fast swipe that coasts, then a slower correction if the score band is wrong.
    private func land(on target: Double, want: Aim, layout: TargetLayout) async {
        let start = model.dial.position
        let approach = start + (target - start) * 0.62
        await sweep(from: start, to: approach, seconds: 0.48)
        model.dial.release()
        await waitForSettle()
        let points = layout.points(at: model.dial.position)
        let good = want == .bullseye ? points == 4 : points == 0
        if !good || abs(model.dial.position - target) > 0.02 {
            await sweep(from: model.dial.position, to: target, seconds: 0.85)
            let now = Date().timeIntervalSinceReferenceDate
            model.dial.grab(target, at: now)
            await dwell(0.05)
            model.dial.grab(target, at: now + 0.08)
            model.dial.release()
            await waitForSettle()
        }
        await dwell(0.35)
    }

    private func sweep(from start: Double, to end: Double, seconds: Double) async {
        let steps = max(10, Int(seconds / 0.016))
        for index in 1...steps {
            let u = Double(index) / Double(steps)
            let eased = u * u
            let position = start + (end - start) * eased
            model.dial.grab(position, at: Date().timeIntervalSinceReferenceDate)
            await dwell(0.016)
        }
    }

    private func waitForSettle() async {
        var spins = 0
        while model.dial.animating && spins < 50 {
            await dwell(0.03)
            spins += 1
        }
    }

    private func type(into keyPath: ReferenceWritableKeyPath<GameModel, String>, _ text: String) async {
        model[keyPath: keyPath] = ""
        var name = ""
        for character in text {
            name.append(character)
            model[keyPath: keyPath] = name
            await dwell(0.11)
        }
    }

    /// Returns once the sheet's frame has stopped moving, so the capture is the sheet and not the dimmed game under it.
    private func waitForSheet() async {
        var previous = CGRect.null
        var stable = 0
        for _ in 0..<24 {
            let sheet = NSApp.windows.first { $0.title == "On the Dial" && $0.frame.width > 200 }?.attachedSheet
            if let sheet, sheet.isVisible, sheet.frame.height > 80 {
                if sheet.frame.equalTo(previous) {
                    stable += 1
                    if stable >= 2 { return }
                } else {
                    stable = 0
                    previous = sheet.frame
                }
            }
            await dwell(0.05)
        }
    }

    private func shot(_ name: String) {
        applyFrame()
        let prefix = Runtime.config.appearance == "dark" ? "dark" : "light"
        WindowShot.save("\(prefix)-\(name)")
        log("shot \(prefix)-\(name)")
    }

    private func applyFrame() {
        guard let screen = NSScreen.main else { return }
        let frame = StageFrame.rect(on: screen)
        for window in NSApp.windows where window.contentView != nil && window.frame.width > 100 {
            window.title = "On the Dial"
            window.setFrame(frame, display: true)
        }
    }

    private func dwell(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    private func log(_ message: String) {
        fputs("DEMO \(message)\n", stdout)
        fflush(stdout)
    }

    private func fail(_ message: String) -> Never {
        fputs("DEMO FAIL \(message)\n", stderr)
        exit(1)
    }
}
#endif
