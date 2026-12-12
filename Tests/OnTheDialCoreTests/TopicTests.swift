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

        let directionWord = [SpectrumCard(id: "o", left: "Up", right: "Down")]
        XCTAssertFalse(TopicLint.problems(in: directionWord, enforceNeedleWords: true).isEmpty)
        let frontWord = [SpectrumCard(id: "p", left: "Hallway rumor", right: "Front page news")]
        XCTAssertFalse(TopicLint.problems(in: frontWord, enforceNeedleWords: true).isEmpty)

        let openDoor = [SpectrumCard(id: "q", left: "Open door", right: "Shut door")]
        XCTAssertEqual(TopicLint.problems(in: openDoor, enforceNeedleWords: true), [])

        let quantity = [
            SpectrumCard(id: "r", left: "Many", right: "Few"),
            SpectrumCard(id: "s", left: "Abundant", right: "Scarce")
        ]
        XCTAssertFalse(TopicLint.problems(in: quantity).isEmpty)

        let schedule = [
            SpectrumCard(id: "t1", left: "Early", right: "Late"),
            SpectrumCard(id: "t2", left: "Ahead of schedule", right: "Behind schedule")
        ]
        XCTAssertFalse(TopicLint.problems(in: schedule).isEmpty)

        let spicy = try BundledCards.spicy()
        XCTAssertEqual(TopicLint.problems(in: spicy, enforceNeedleWords: true), [])
    }

    func testAuditGivesEveryPairThreeExamplesInOrder() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let text = try String(contentsOf: root.appendingPathComponent("docs/topic-audit.md"), encoding: .utf8)
        XCTAssertFalse(text.contains("| Rough draft / Final draft | cut |"))
        XCTAssertFalse(text.contains("| Acoustic / Electric | cut |"))
        var examples: [String: (String, String, String)] = [:]
        for raw in text.split(separator: "\n") {
            let line = String(raw)
            guard line.hasPrefix("|") else { continue }
            let cells = line.split(separator: "|", omittingEmptySubsequences: false).map {
                $0.trimmingCharacters(in: .whitespaces)
            }
            guard cells.count >= 8 else { continue }
            let pair = cells[1]
            let rating = cells[2]
            guard rating == "clear", pair.contains(" / ") else { continue }
            let leftExample = cells[4]
            let middle = cells[5]
            let rightExample = cells[6]
            XCTAssertFalse(leftExample.isEmpty, pair)
            XCTAssertFalse(middle.isEmpty, pair)
            XCTAssertFalse(rightExample.isEmpty, pair)
            examples[pair.lowercased()] = (leftExample, middle, rightExample)
        }
        let family = try BundledCards.family()
        let spicy = try BundledCards.spicy()
        for card in family + spicy {
            let key = "\(card.left) / \(card.right)".lowercased()
            XCTAssertNotNil(examples[key], key)
        }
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
                    for word in CardValidation.words(side) where directionWords.contains(word) {
                        found.append("direction word \(word) in \(side)")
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

    /// Direction words that sit awkwardly beside the left/right needle.
    static let directionWords: Set<String> = [
        "up", "down", "front", "back", "top", "bottom", "north", "south", "east", "west"
    ]

    /// Synonym clusters. A deck may use each cluster once.
    static let synonymClusters: [[String]] = [
        ["win", "lose", "triumph", "disaster", "success", "failure", "victory", "defeat"],
        ["kind", "mean", "cruel", "welcoming", "unfriendly", "friendly", "hostile"],
        ["shy", "outgoing", "reserved", "bold", "wallflower", "showman", "introvert", "extrovert"],
        ["together", "alone", "group", "solo", "crowd"],
        ["friend", "enemy", "teammate", "opponent", "ally", "rival"],
        ["tall", "short"],
        ["rough", "draft", "final", "finished", "unfinished", "start", "finish", "rehearsal", "opening"],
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
        ["big", "small"],
        ["many", "few", "abundant", "scarce", "plenty", "all", "none"],
        ["love", "hate", "loved", "ignored", "romantic", "platonic"],
        ["rich", "poor", "cheap", "expensive", "budget", "luxury", "basic", "free", "paid", "fare", "money", "meter"],
        ["handmade", "factory", "homemade", "takeout", "homegrown", "store-bought"],
        ["planned", "spontaneous", "recipe", "improvised", "book", "rules", "jam", "scripted"],
        ["obvious", "subtle", "visible", "invisible"],
        ["fancy", "plain", "sparse", "ornate"],
        ["healthy", "junk", "balanced", "fries"],
        ["still", "choppy", "kiddie", "pool", "ocean"],
        ["drizzle", "downpour", "drip", "gush"],
        ["early", "late", "ahead", "behind", "schedule"],
        ["busy", "idle", "booked", "solid"],
        ["famous", "unknown", "appeal", "niche", "mass"],
        ["serious", "silly", "playful", "stern"],
        ["lively", "worn", "rested", "deprived", "spry", "stiff-jointed"],
        ["sweet", "sour", "bitter", "honeyed"],
        ["full", "empty", "satisfied", "peckish"],
        ["fresh", "stale", "picked", "long-hauled", "fermented", "newly"],
        ["pristine", "battered", "frayed", "intact", "display", "reader"],
        ["keeping", "tossing", "leftovers", "throws", "away"],
        ["hot", "cold", "barefoot", "bundled", "cooling", "warming"],
        ["camouflaged", "stands"],
        ["specific", "vague", "numbered", "hand-wavy"],
        ["hum", "dominant"],
        ["pocketable", "bulky"],
        ["thick", "thin", "runny", "firmly"],
        ["signed", "printed", "cursive", "block"],
        ["spicy", "mild"]
    ]
}
