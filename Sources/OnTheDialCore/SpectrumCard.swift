import Foundation

public struct SpectrumCard: Codable, Equatable, Sendable, Identifiable, Hashable {
    public let id: String
    public let left: String
    public let right: String

    public init(id: String, left: String, right: String) {
        self.id = id
        self.left = left
        self.right = right
    }
}

public struct CardFile: Codable, Equatable, Sendable {
    public var pack: String
    public var cards: [SpectrumCard]

    public init(pack: String, cards: [SpectrumCard]) {
        self.pack = pack
        self.cards = cards
    }
}

public struct CardIssue: Error, Equatable, CustomStringConvertible, Sendable {
    public let description: String

    public init(_ description: String) {
        self.description = description
    }
}

public enum CardValidation {
    public static let maximumEndLength = 48
    public static let maximumWordsPerSide = 3
    public static let bannedWords = ["wavelength"]

    public static func words(_ raw: String) -> [String] {
        normalize(raw).split(separator: " ").map(String.init)
    }

    public static func firstWord(_ raw: String) -> String {
        words(raw).first ?? ""
    }

    /// A leading "a" or "an" has to match the next word's sound.
    public static func articleAgrees(_ raw: String) -> Bool {
        let parts = words(raw)
        guard let article = parts.first, article == "a" || article == "an" else { return true }
        guard parts.count >= 2 else { return false }
        let vowel = startsWithVowelSound(parts[1])
        return article == "an" ? vowel : !vowel
    }

    public static func startsWithVowelSound(_ word: String) -> Bool {
        let anWords = ["hour", "honest", "honor", "honour", "heir"]
        let aWords = ["uni", "use", "user", "usual", "euro", "one", "once", "ufo"]
        if anWords.contains(where: { word.hasPrefix($0) }) { return true }
        if aWords.contains(where: { word.hasPrefix($0) }) { return false }
        guard let first = word.first else { return false }
        return "aeiou".contains(first)
    }

    /// How many sides may share a first word: at most 1% of the deck.
    public static func firstWordLimit(for count: Int) -> Int {
        max(1, count / 100)
    }

    public static func normalize(_ raw: String) -> String {
        let pieces = raw.split(whereSeparator: { $0.isWhitespace })
        return pieces.joined(separator: " ").lowercased()
    }

    /// Unordered key so a reversed pair collides with the original.
    public static func pairKey(left: String, right: String) -> String {
        let a = normalize(left)
        let b = normalize(right)
        if a <= b {
            return a + "\u{1F}" + b
        }
        return b + "\u{1F}" + a
    }

    public static func secondWord(_ raw: String) -> String? {
        let parts = words(raw)
        guard parts.count >= 2 else { return nil }
        return parts[1]
    }

    /// Last word on a side with two or more words. Endings such as plate, bowl, and feast collect here.
    public static func templateSuffix(_ raw: String) -> String? {
        let parts = words(raw)
        guard parts.count >= 2 else { return nil }
        return parts.last
    }

    public static func validate(
        _ cards: [SpectrumCard],
        minimumCount: Int?,
        maximumWords: Int? = nil,
        enforceFirstWordCap: Bool = false,
        enforceShapeCap: Bool = false
    ) throws {
        if let minimumCount, cards.count < minimumCount {
            throw CardIssue("expected at least \(minimumCount) cards, found \(cards.count)")
        }
        var ids = Set<String>()
        var keys = Set<String>()
        ids.reserveCapacity(cards.count)
        keys.reserveCapacity(cards.count)
        for card in cards {
            if card.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw CardIssue("empty id")
            }
            if !ids.insert(card.id).inserted {
                throw CardIssue("duplicate id \(card.id)")
            }
            let left = card.left
            let right = card.right
            if left.contains("\n") || right.contains("\n") {
                throw CardIssue("newline in \(card.id)")
            }
            let normL = normalize(left)
            let normR = normalize(right)
            if normL.isEmpty || normR.isEmpty {
                throw CardIssue("empty end on \(card.id)")
            }
            if normL.count > maximumEndLength || normR.count > maximumEndLength {
                throw CardIssue("end too long on \(card.id)")
            }
            if normL == normR {
                throw CardIssue("both ends match on \(card.id)")
            }
            if let banned = bannedWords.first(where: { normL.contains($0) || normR.contains($0) }) {
                throw CardIssue("banned word \(banned) on \(card.id)")
            }
            if !articleAgrees(left) || !articleAgrees(right) {
                throw CardIssue("article mismatch on \(card.id): \(left) / \(right)")
            }
            let key = pairKey(left: left, right: right)
            if !keys.insert(key).inserted {
                throw CardIssue("duplicate pair \(card.id): \(left) / \(right)")
            }
            if let maxWords = maximumWords {
                if words(left).count > maxWords || words(right).count > maxWords || words(left).isEmpty {
                    throw CardIssue("word count on \(card.id): \(left) / \(right)")
                }
            }
        }
        if enforceFirstWordCap {
            try validateFirstWordCap(cards)
        }
        if enforceShapeCap {
            try validateShapeCap(cards)
        }
    }

    public static func validateFirstWordCap(_ cards: [SpectrumCard]) throws {
        var counts: [String: Int] = [:]
        for card in cards {
            for side in [card.left, card.right] {
                let word = firstWord(side)
                counts[word, default: 0] += 1
            }
        }
        let limit = firstWordLimit(for: cards.count)
        for (word, count) in counts where count > limit {
            throw CardIssue("first word \"\(word)\" covers \(count) sides; limit is \(limit)")
        }
    }

    /// Same 1% ceiling as the first-word rule, applied to second words and to template endings.
    public static func validateShapeCap(_ cards: [SpectrumCard]) throws {
        var seconds: [String: Int] = [:]
        var suffixes: [String: Int] = [:]
        for card in cards {
            for side in [card.left, card.right] {
                if let word = secondWord(side) {
                    seconds[word, default: 0] += 1
                }
                if let word = templateSuffix(side) {
                    suffixes[word, default: 0] += 1
                }
            }
        }
        let limit = firstWordLimit(for: cards.count)
        for (word, count) in seconds where count > limit {
            throw CardIssue("second word \"\(word)\" covers \(count) sides; limit is \(limit)")
        }
        for (word, count) in suffixes where count > limit {
            throw CardIssue("template suffix \"\(word)\" covers \(count) sides; limit is \(limit)")
        }
        let prefixed = prefixPairCount(cards)
        if cards.count > 0, Double(prefixed) / Double(cards.count) >= 0.02 {
            throw CardIssue("prefix pairs \(prefixed) of \(cards.count) are not under 2%")
        }
    }

    /// One side's words are the start of the other side, as in "Kohlrabi / Kohlrabi slaw".
    public static func prefixPairCount(_ cards: [SpectrumCard]) -> Int {
        cards.reduce(into: 0) { count, card in
            let left = words(card.left)
            let right = words(card.right)
            guard !left.isEmpty, !right.isEmpty, left != right else { return }
            if right.starts(with: left) || left.starts(with: right) {
                count += 1
            }
        }
    }
}

public enum BundledCards {
    public static func family() throws -> [SpectrumCard] {
        try load(resource: "family-cards")
    }

    public static func spicy() throws -> [SpectrumCard] {
        try load(resource: "spicy-cards")
    }

    public static func load(resource: String) throws -> [SpectrumCard] {
        guard let url = Bundle.module.url(forResource: resource, withExtension: "json") else {
            throw CardIssue("missing resource \(resource).json")
        }
        let data = try Data(contentsOf: url)
        let file = try JSONDecoder().decode(CardFile.self, from: data)
        return file.cards
    }

    public static func pool(includeSpicy: Bool) throws -> [SpectrumCard] {
        if includeSpicy {
            return try family() + spicy()
        }
        return try family()
    }
}
