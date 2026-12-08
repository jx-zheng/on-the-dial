import XCTest
@testable import OnTheDialCore

final class TopicTests: XCTestCase {
    func testBundledTopicsArePlainPairs() throws {
        let cards = try BundledCards.family()
        XCTAssertGreaterThanOrEqual(cards.count, 186)
        XCTAssertEqual(TopicLint.problems(in: cards), [])
    }

    func testTopicLintCatchesBadPairs() {
        let duplicate = [
            SpectrumCard(id: "a", left: "Hot", right: "Cold"),
            SpectrumCard(id: "b", left: "Cold", right: "Hot")
        ]
        XCTAssertFalse(TopicLint.problems(in: duplicate).isEmpty)

        let empty = [SpectrumCard(id: "c", left: "   ", right: "Cold")]
        XCTAssertFalse(TopicLint.problems(in: empty).isEmpty)

        let long = [SpectrumCard(id: "d", left: "One two three four", right: "Cold")]
        XCTAssertFalse(TopicLint.problems(in: long).isEmpty)

        let same = [SpectrumCard(id: "e", left: "Hot", right: "hot")]
        XCTAssertFalse(TopicLint.problems(in: same).isEmpty)

        let binary = [SpectrumCard(id: "f", left: "Open door", right: "Yes")]
        XCTAssertFalse(TopicLint.problems(in: binary).isEmpty)

        let allowed = [SpectrumCard(id: "g", left: "Open door", right: "Shut door")]
        XCTAssertEqual(TopicLint.problems(in: allowed), [])

        let repeatedSide = [
            SpectrumCard(id: "h", left: "Tall", right: "Short"),
            SpectrumCard(id: "i", left: "Long", right: "Short")
        ]
        XCTAssertFalse(TopicLint.problems(in: repeatedSide).isEmpty)
    }

    func testSideCallCopyNamesTheNeedle() {
        XCTAssertEqual(SideCallCopy.headline, "Is the target left or right of the needle?")
        XCTAssertEqual(
            SideCallCopy.subline(team: "Meteors", leftWord: "Hot"),
            "Meteors decides. Left means toward Hot."
        )
        XCTAssertEqual(SideCallCopy.leftButton, "Left of the needle")
        XCTAssertEqual(SideCallCopy.rightButton, "Right of the needle")
        XCTAssertEqual(SideCallCopy.leftHint, "The hidden target is left of the needle.")
        XCTAssertEqual(SideCallCopy.rightHint, "The hidden target is right of the needle.")
        XCTAssertFalse(SideCallCopy.headline.lowercased().contains("center"))
    }
}

enum TopicLint {
    static func problems(in cards: [SpectrumCard]) -> [String] {
        var found: [String] = []
        var keys = Set<String>()
        var completeSides: [String: String] = [:]
        for card in cards {
            let left = CardValidation.words(card.left)
            let right = CardValidation.words(card.right)
            if left.isEmpty || right.isEmpty {
                found.append("empty side \(card.id)")
            }
            if left.count > 3 || right.count > 3 {
                found.append("too many words \(card.id)")
            }
            if !left.isEmpty, left == right {
                found.append("identical ends \(card.id)")
            }
            let key = CardValidation.pairKey(left: card.left, right: card.right)
            if !keys.insert(key).inserted {
                found.append("duplicate \(card.left) / \(card.right)")
            }
            for side in [card.left, card.right] {
                let normalized = CardValidation.normalize(side)
                if bannedCompleteSides.contains(normalized) {
                    found.append("banned side \(side)")
                }
                if let previous = completeSides[normalized] {
                    found.append("side \(side) repeats \(previous)")
                } else {
                    completeSides[normalized] = "\(card.left) / \(card.right)"
                }
            }
        }
        return found
    }

    /// Binary and role words that are not a scale when they are the whole side.
    /// "Open door" is a different side from "Open".
    static let bannedCompleteSides: Set<String> = [
        "yes", "no", "true", "false", "open", "closed", "left", "right", "in", "out",
        "before", "after", "buy", "sell", "stop", "go", "alive", "dead", "guilty", "innocent",
        "accepted", "rejected", "arrive", "depart", "question", "answer", "problem", "solution",
        "cause", "effect", "input", "output", "supply", "demand", "guest", "host", "buyer", "seller",
        "more", "less", "first", "last", "first try", "last try", "sure thing", "coin flip"
    ]
}
