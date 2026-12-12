import OnTheDialCore
import XCTest

final class GameplayUITests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private var appearance: String {
        setting("ONT_APPEARANCE", file: "appearance", fallback: "dark")
    }

    private var fast: Bool {
        setting("ONT_PACE", file: "pace", fallback: "") == "fast"
    }

    private var shotDir: URL {
        let raw = setting("ONT_SHOT_DIR", file: "shots", fallback: NSTemporaryDirectory())
        let url = URL(fileURLWithPath: raw, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func setting(_ key: String, file: String, fallback: String) -> String {
        if let value = ProcessInfo.processInfo.environment[key], !value.isEmpty {
            return value
        }
        let url = URL(fileURLWithPath: "/tmp/onthedial-\(file)")
        if let text = try? String(contentsOf: url, encoding: .utf8) {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        return fallback
    }

    func testScriptedMatch() throws {
        launch()
        tap("welcomeNewGame")
        replace("teamName.amber", "Comets")
        replace("teamName.violet", "Meteors")
        tap("setupNext")
        let spicy = spicyControl()
        XCTAssertTrue(spicy.waitForExistence(timeout: 5), app.debugDescription)
        spicy.click()
        beat()
        shot("setup")
        spicy.click()
        beat()

        tap("startGame")
        XCTAssertTrue(app.buttons["showTarget"].waitForExistence(timeout: 8), app.debugDescription)
        shot("look-away")
        tap("showTarget")
        let hide = app.buttons["hideTarget"]
        XCTAssertTrue(hide.waitForExistence(timeout: 8), app.debugDescription)
        beat()
        let center = number("center")
        XCTAssertGreaterThan(center, 0, "hide value \(String(describing: hide.value)) label \(hide.label)")
        XCTAssertLessThan(center, 1)
        let clue = app.textFields["clueField"]
        if clue.waitForExistence(timeout: 3) {
            clue.click()
            clue.typeText("Tuesday soup")
        }
        shot("psychic-reveal")
        tap("hideTarget")
        shot("team-guessing")

        moveNeedle(to: missPosition(center))
        let placed = number("needle")
        XCTAssertGreaterThan(placed, 0, "needle readout before lock in")
        tap("lockIn")
        shot("opponent-call")
        tap(placed < center ? "callRight" : "callLeft")
        XCTAssertTrue(app.buttons["continueRound"].waitForExistence(timeout: 8), app.debugDescription)
        beat()
        shot("reveal-score")
        let mute = app.buttons["muteButton"]
        XCTAssertEqual(score("amber"), 0, "mute value \(String(describing: mute.value)) label \(mute.label)")
        XCTAssertEqual(score("violet"), 2, "mute value \(String(describing: mute.value)) label \(mute.label)")

        tap("historyButton")
        XCTAssertTrue(app.staticTexts["historySheet"].waitForExistence(timeout: 5), app.debugDescription)
        shot("history")
        tap("closeSheet")
        tap("howToButton")
        XCTAssertTrue(app.staticTexts["howToSheet"].waitForExistence(timeout: 5), app.debugDescription)
        shot("how-to")
        tap("closeSheet")

        // Violet bullseye: 0-6
        play(kind: .bullseye)
        XCTAssertEqual(score("amber"), 0)
        XCTAssertEqual(score("violet"), 6)

        // Amber bullseye: 4-6 catch-up
        play(kind: .bullseye)
        XCTAssertEqual(score("amber"), 4)
        XCTAssertEqual(score("violet"), 6)
        XCTAssertTrue(app.staticTexts["catchUpBanner"].waitForExistence(timeout: 4), app.debugDescription)
        shot("catch-up")

        tap("undoButton")
        beat()
        XCTAssertEqual(score("amber"), 0, "undo returns to the side call with the points off")
        XCTAssertEqual(score("violet"), 6)
        XCTAssertFalse(app.staticTexts["catchUpBanner"].exists)
        XCTAssertTrue(app.buttons["callLeft"].waitForExistence(timeout: 4))
        tap("callLeft")
        XCTAssertTrue(app.staticTexts["catchUpBanner"].waitForExistence(timeout: 4))

        play(kind: .bullseye)
        XCTAssertEqual(score("amber"), 8)
        XCTAssertEqual(score("violet"), 6)
        XCTAssertFalse(app.staticTexts["catchUpBanner"].exists)

        play(kind: .bullseye)
        XCTAssertTrue(app.staticTexts["winBanner"].waitForExistence(timeout: 6), app.debugDescription)
        XCTAssertEqual(score("violet"), 10)
        XCTAssertEqual(score("amber"), 8)
        beat()
        shot("win")

        tap("undoButton")
        beat()
        XCTAssertFalse(app.staticTexts["winBanner"].exists)
        XCTAssertEqual(score("amber"), 8)
        XCTAssertEqual(score("violet"), 6)
        XCTAssertTrue(app.buttons["callLeft"].waitForExistence(timeout: 4))
        tap("callLeft")
        XCTAssertTrue(app.staticTexts["winBanner"].waitForExistence(timeout: 6), app.debugDescription)
        mark("finished")
    }

    private enum Aim { case bullseye, miss }

    private func launch() {
        app = XCUIApplication()
        app.launchArguments = ["--uitest", "--seed", "424242", "--appearance", appearance, "--win-target", "10"]
        if fast { app.launchArguments.append("--reduce-motion") }
        try? FileManager.default.removeItem(atPath: "/tmp/onthedial-launch.txt")
        app.launch()
        app.activate()
        mark("started")
        let trace = (try? String(contentsOfFile: "/tmp/onthedial-launch.txt", encoding: .utf8)) ?? "no-trace"
        XCTAssertTrue(app.buttons["welcomeNewGame"].waitForExistence(timeout: 20), "trace=\(trace) windows=\(app.windows.count)")
    }

    private func play(kind: Aim, alreadyStarted: Bool = false) {
        if !alreadyStarted {
            XCTAssertTrue(app.buttons["continueRound"].waitForExistence(timeout: 8), app.debugDescription)
            tap("continueRound")
        }
        XCTAssertTrue(app.buttons["showTarget"].waitForExistence(timeout: 8), app.debugDescription)
        tap("showTarget")
        XCTAssertTrue(dialElement().waitForExistence(timeout: 8), app.debugDescription)
        let center = number("center")
        XCTAssertGreaterThan(center, 0.01, "center \(center) value \(dialElement().value ?? "nil")")
        tap("hideTarget")
        let target = kind == .bullseye ? center : missPosition(center)
        moveNeedle(to: target)
        let placed = number("needle")
        XCTAssertGreaterThan(placed, 0, "needle readout before lock in")
        tap("lockIn")
        if kind == .miss {
            tap(placed < center ? "callRight" : "callLeft")
        } else {
            tap("callLeft")
        }
        if !app.staticTexts["winBanner"].waitForExistence(timeout: 1) {
            XCTAssertTrue(app.buttons["continueRound"].waitForExistence(timeout: 8), app.debugDescription)
        }
        beat()
    }

    private func moveNeedle(to target: Double) {
        let dial = dialElement()
        XCTAssertTrue(dial.waitForExistence(timeout: 5), app.debugDescription)
        app.activate()
        let frame = dial.frame
        let current = number("needle")
        let start = DialLayout.point(position: current < 0 ? 0.5 : current, width: frame.width, height: frame.height)
        let end = DialLayout.point(position: target, width: frame.width, height: frame.height)
        let begin = dial.coordinate(withNormalizedOffset: CGVector(
            dx: clamp(CGFloat(start.x) / frame.width),
            dy: clamp(CGFloat(start.y) / frame.height)
        ))
        let finish = dial.coordinate(withNormalizedOffset: CGVector(
            dx: clamp(CGFloat(end.x) / frame.width),
            dy: clamp(CGFloat(end.y) / frame.height)
        ))
        begin.press(forDuration: 0.2, thenDragTo: finish)
        settle()
        // Two degrees is inside the centre band and still clear of a miss.
        if abs(target - number("needle")) < 0.012 { return }
        var spins = 0
        while spins < 40 {
            let now = number("needle")
            let delta = target - now
            if abs(delta) < 0.012 { return }
            let identifier: String
            if abs(delta) >= (10.0 / 180.0) {
                identifier = delta > 0 ? "nudgeRight" : "nudgeLeft"
            } else {
                identifier = delta > 0 ? "stepRight" : "stepLeft"
            }
            let button = app.buttons[identifier]
            XCTAssertTrue(button.waitForExistence(timeout: 3), identifier)
            button.click()
            usleep(fast ? 15_000 : 20_000)
            spins += 1
        }
        let landed = number("needle")
        if abs(target - landed) < 0.012 { return }
        XCTFail("needle \(landed) never reached \(target)")
    }

    private func settle() {
        var last = number("needle")
        for _ in 0..<20 {
            usleep(fast ? 20_000 : 35_000)
            let now = number("needle")
            if abs(now - last) < 0.0008 { return }
            last = now
        }
    }

    private func missPosition(_ center: Double) -> Double {
        if center + 0.42 <= 1 { return min(0.98, center + 0.42) }
        return max(0.02, center - 0.42)
    }

    private func dialElement() -> XCUIElement {
        let other = app.otherElements["dial"]
        if other.waitForExistence(timeout: 2) { return other }
        let slider = app.sliders["dial"]
        if slider.waitForExistence(timeout: 2) { return slider }
        return other
    }

    private func number(_ key: String) -> Double {
        let element = key == "center" ? app.buttons["hideTarget"] : app.buttons["lockIn"]
        guard element.exists else { return -1 }
        let raw: String
        if let text = element.value as? String, !text.isEmpty {
            raw = text
        } else if let value = element.value {
            raw = String(describing: value)
        } else {
            raw = element.label
        }
        let token = raw.split(whereSeparator: { !$0.isNumber && $0 != "." && $0 != "-" }).last.map(String.init) ?? ""
        return Double(token) ?? -1
    }

    private func score(_ team: String) -> Int {
        let button = app.buttons["muteButton"]
        guard button.exists else { return -999 }
        let raw: String
        if let text = button.value as? String {
            raw = text
        } else {
            raw = String(describing: button.value ?? "")
        }
        let parts = raw.split(separator: " ").compactMap { Int($0) }
        guard parts.count >= 2 else { return -999 }
        return team == "amber" ? parts[0] : parts[1]
    }

    private func spicyControl() -> XCUIElement {
        let toggle = app.switches["spicyToggle"]
        if toggle.waitForExistence(timeout: 4) { return toggle }
        let box = app.checkBoxes["spicyToggle"]
        if box.waitForExistence(timeout: 2) { return box }
        return toggle
    }

    @discardableResult
    private func tap(_ identifier: String) -> XCUIElement {
        let button = app.buttons[identifier]
        XCTAssertTrue(button.waitForExistence(timeout: 8), "missing \(identifier)\n\(app.debugDescription)")
        button.click()
        beat()
        return button
    }

    private func replace(_ identifier: String, _ text: String) {
        let field = app.textFields[identifier]
        XCTAssertTrue(field.waitForExistence(timeout: 5), app.debugDescription)
        field.click()
        field.typeKey("a", modifierFlags: [.command])
        field.typeText(text)
    }

    private func shot(_ name: String) {
        let titled = app.windows["On the Dial"]
        let image = titled.exists ? titled.screenshot() : app.screenshot()
        let attachment = XCTAttachment(screenshot: image)
        attachment.name = "\(appearance)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("onthedial-shots", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("\(appearance)-\(name).png")
        if (try? image.pngRepresentation.write(to: url)) != nil {
            print("SHOT \(url.path)")
        } else {
            print("SHOT-ATTACHMENT-ONLY \(appearance)-\(name)")
        }
        let capture = app.buttons["capture-\(name)"]
        if capture.waitForExistence(timeout: 2) {
            capture.click()
        }
    }

    private func beat() {
        usleep(fast ? 30_000 : 70_000)
    }

    private func mark(_ name: String) {
        let dir = setting("ONT_MARK_DIR", file: "marks", fallback: NSTemporaryDirectory())
        let folder = URL(fileURLWithPath: dir, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(name)
        try? "\(Date().timeIntervalSince1970)\n".write(to: url, atomically: true, encoding: .utf8)
    }

    private func clamp(_ value: CGFloat) -> CGFloat { min(0.98, max(0.02, value)) }
}
