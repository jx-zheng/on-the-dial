import XCTest
@testable import OnTheDialCore

final class CoverTests: XCTestCase {
    func testTargetZoneMatchesTheCoverBeforeReveal() {
        let layout = DialProportions.layout(center: 0.42)
        let hidden: [Phase] = [.lookAway, .teamGuess, .opponentCall]
        let shown: [Phase] = [.psychicPeek, .reveal, .gameOver]
        for dark in [false, true] {
            let cover = DialCover.color(dark: dark)
            for phase in hidden {
                let pixels = DialCover.targetZonePixels(layout: layout, phase: phase, dark: dark)
                XCTAssertFalse(pixels.isEmpty)
                for pixel in pixels {
                    XCTAssertEqual(pixel, cover, "\(phase) dark=\(dark)")
                }
            }
            for phase in shown {
                let pixels = DialCover.targetZonePixels(layout: layout, phase: phase, dark: dark)
                XCTAssertTrue(pixels.contains { $0 != cover }, "\(phase) should show the fan")
                for pixel in pixels {
                    XCTAssertTrue(
                        pixel == cover || pixel == BandInk.fill2 || pixel == BandInk.fill3 || pixel == BandInk.fill4
                    )
                }
            }
        }
        XCTAssertEqual(DialCover.opacity, 1)
    }

    func testSideCallHidesTheAxisArrowInEveryOtherPhaseItStays() {
        let phases: [Phase] = [.setup, .lookAway, .psychicPeek, .teamGuess, .opponentCall, .reveal, .gameOver]
        for phase in phases {
            let shown = DialCover.showsAxisArrow(in: phase)
            if phase == .opponentCall {
                XCTAssertFalse(shown)
            } else {
                XCTAssertTrue(shown, "\(phase)")
            }
        }
    }

    func testClueGiverTurnHidesNeedle() {
        let phases: [Phase] = [.setup, .lookAway, .psychicPeek, .teamGuess, .opponentCall, .reveal, .gameOver]
        for phase in phases {
            let shown = DialCover.showsNeedle(in: phase)
            if phase == .lookAway || phase == .psychicPeek {
                XCTAssertFalse(shown, "\(phase)")
            } else {
                XCTAssertTrue(shown, "\(phase)")
            }
        }
    }
}
