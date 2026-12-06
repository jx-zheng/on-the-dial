import Foundation

public struct DeckState: Codable, Equatable, Sendable {
    public var cards: [SpectrumCard]
    public var index: Int

    public init(cards: [SpectrumCard], index: Int = 0) {
        self.cards = cards
        self.index = index
    }

    public var exhausted: Bool { index >= cards.count }

    public mutating func shuffle(using rng: inout SeededRNG) {
        guard cards.count > 1 else { return }
        var i = cards.count - 1
        while i > 0 {
            let j = rng.int(below: i + 1)
            if i != j {
                cards.swapAt(i, j)
            }
            i -= 1
        }
    }

    /// Draws the next card. When the deck is spent, shuffles the same pool
    /// and starts over. Within one pass every card appears once.
    public mutating func drawNext(using rng: inout SeededRNG) -> SpectrumCard {
        precondition(!cards.isEmpty, "empty deck")
        if index >= cards.count {
            shuffle(using: &rng)
            index = 0
        }
        let card = cards[index]
        index += 1
        return card
    }
}
