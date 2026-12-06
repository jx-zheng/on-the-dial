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

    public static func validate(_ cards: [SpectrumCard], minimumCount: Int?) throws {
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
            if normL.contains("wavelength") || normR.contains("wavelength") {
                throw CardIssue("banned word on \(card.id)")
            }
            let key = pairKey(left: left, right: right)
            if !keys.insert(key).inserted {
                throw CardIssue("duplicate pair \(card.id): \(left) / \(right)")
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
