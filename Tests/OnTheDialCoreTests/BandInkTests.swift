import XCTest
@testable import OnTheDialCore

final class BandInkTests: XCTestCase {
    func testInkClearsWCAGAAOnEveryBand() {
        for points in [2, 3, 4] {
            let fill = BandInk.fill(for: points)
            let ink = BandInk.ink(for: points)
            let ratio = BandInk.contrast(ink, fill)
            XCTAssertGreaterThanOrEqual(
                ratio,
                4.5,
                "band \(points) ink/fill contrast \(ratio) is below WCAG AA"
            )
        }
    }

    func testBlackBeatsWhiteOnTheseFills() {
        for points in [2, 3, 4] {
            XCTAssertEqual(BandInk.ink(for: points), BandInk.black)
        }
    }
}
