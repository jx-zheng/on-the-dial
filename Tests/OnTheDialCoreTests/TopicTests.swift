import XCTest
@testable import OnTheDialCore

final class TopicTests: XCTestCase {
    func testBundledTopicsArePlainPairs() throws {
        let cards = try BundledCards.family()
        XCTAssertGreaterThanOrEqual(cards.count, 264)
        XCTAssertEqual(TopicLint.problems(in: cards, enforceNeedleWords: true), [])
    }

    func testTopicLintCatchesBadPairs() throws {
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

        let binaryWord = [SpectrumCard(id: "j", left: "Win", right: "Lose")]
        XCTAssertFalse(TopicLint.problems(in: binaryWord).isEmpty)

        let sameCluster = [
            SpectrumCard(id: "k", left: "Kind", right: "Mean"),
            SpectrumCard(id: "l", left: "Friendly", right: "Hostile")
        ]
        XCTAssertFalse(TopicLint.problems(in: sameCluster).isEmpty)

        let needleWord = [SpectrumCard(id: "n", left: "Main road", right: "Side street")]
        XCTAssertFalse(TopicLint.problems(in: needleWord, enforceNeedleWords: true).isEmpty)

        let spicy = try BundledCards.spicy()
        XCTAssertEqual(TopicLint.problems(in: spicy), [])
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
    static func problems(in cards: [SpectrumCard], enforceNeedleWords: Bool = false) -> [String] {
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
                if enforceNeedleWords {
                    for word in CardValidation.words(side) where needleClashWords.contains(word) {
                        found.append("needle word \(word) in \(side)")
                    }
                }
                if let previous = completeSides[normalized] {
                    found.append("side \(side) repeats \(previous)")
                } else {
                    completeSides[normalized] = "\(card.left) / \(card.right)"
                }
            }
        }
        found.append(contentsOf: clusterProblems(in: cards))
        return found
    }

    /// A pair belongs to a cluster when each side uses a word from that cluster.
    /// Two pairs in one cluster are the same scale.
    static func clusterProblems(in cards: [SpectrumCard]) -> [String] {
        var owners: [Int: String] = [:]
        var found: [String] = []
        for card in cards {
            let left = Set(CardValidation.words(card.left))
            let right = Set(CardValidation.words(card.right))
            let label = "\(card.left) / \(card.right)"
            for (index, cluster) in synonymClusters.enumerated() {
                let words = Set(cluster)
                guard !left.isDisjoint(with: words), !right.isDisjoint(with: words) else { continue }
                if let previous = owners[index] {
                    found.append("same scale as \(previous): \(label)")
                } else {
                    owners[index] = label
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
        "more", "less", "first", "last", "first try", "last try", "sure thing", "coin flip",
        "win", "lose", "finished", "unfinished"
    ]

    /// Words that clash with calling a side of the needle.
    static let needleClashWords: Set<String> = [
        "left", "right", "center", "centre", "central", "middle", "needle",
        "side", "sides", "target", "aside", "sideways"
    ]

    /// Synonym clusters. A deck may use each cluster once.
    static let synonymClusters: [[String]] = [
        ["win", "lose", "triumph", "disaster", "success", "failure", "victory", "defeat"],
        ["kind", "mean", "cruel", "welcoming", "unfriendly", "friendly", "hostile"],
        ["shy", "outgoing", "reserved", "bold", "wallflower", "showman", "introvert", "extrovert"],
        ["together", "alone", "group", "solo", "crowd"],
        ["friend", "enemy", "teammate", "opponent", "ally", "rival"],
        ["tall", "short"],
        ["abundant", "scarce", "plenty"],
        ["rough", "draft", "final", "finished", "unfinished"],
        ["browsing", "paying", "shopping"],
        ["happy", "sad", "upbeat", "gloomy"],
        ["always", "never", "often", "rarely"],
        ["certain", "unsure", "likely", "unlikely"],
        ["good", "bad"],
        ["fast", "slow", "parked", "speeding"],
        ["old", "young", "child", "adult"],
        ["proven", "rumored", "fact", "opinion"],
        ["expected", "surprise", "predictable", "unexpected"],
        ["risky", "cautious", "risk"],
        ["formal", "casual", "sneakers", "dressy"],
        ["loud", "quiet"],
        ["bright", "dark"],
        ["big", "small"]
    ]
}
