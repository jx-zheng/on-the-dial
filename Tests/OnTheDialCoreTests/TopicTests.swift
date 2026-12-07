import XCTest
@testable import OnTheDialCore

final class TopicTests: XCTestCase {
    func testBundledTopicsArePlainPairs() throws {
        let cards = try BundledCards.family()
        XCTAssertGreaterThanOrEqual(cards.count, 150)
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
    }
}

enum TopicLint {
    static func problems(in cards: [SpectrumCard]) -> [String] {
        var found: [String] = []
        var keys = Set<String>()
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
        }
        return found
    }
}
