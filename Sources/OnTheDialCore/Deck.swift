import Foundation

public struct DeckState: Codable, Equatable, Sendable {
    public var cards: [SpectrumCard]
    public var index: Int

    public init(cards: [SpectrumCard], index: Int = 0) {
        self.cards = cards
        self.index = index
    }

    public var exhausted: Bool { index >= cards.count }

    /// False when a saved position would read off the end of the deck.
    public var positionIsValid: Bool {
        !cards.isEmpty && index >= 0 && index <= cards.count
    }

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
            let justPlayed = cards.last
            shuffle(using: &rng)
            if cards.count > 1, let justPlayed, cards[0].id == justPlayed.id {
                let swap = 1 + rng.int(below: cards.count - 1)
                cards.swapAt(0, swap)
            }
            index = 0
        }
        if index < 0 {
            index = 0
        }
        let card = cards[index]
        index += 1
        return card
    }

    /// Draws the next card whose id is not in `avoiding`. Seen cards stay out
    /// until the unseen pool is empty.
    public mutating func drawUnseen(using rng: inout SeededRNG, avoiding: Set<String>) -> SpectrumCard {
        precondition(!cards.isEmpty, "empty deck")
        if index < 0 { index = 0 }
        var cursor = index
        while cursor < cards.count, avoiding.contains(cards[cursor].id) {
            cursor += 1
        }
        if cursor < cards.count {
            if cursor != index {
                cards.swapAt(index, cursor)
            }
            let card = cards[index]
            index += 1
            return card
        }
        let justPlayed = index > 0 ? cards[index - 1].id : cards.last?.id
        let fresh = cards.filter { !avoiding.contains($0.id) }
        cards = fresh.isEmpty ? cards : fresh
        shuffle(using: &rng)
        if cards.count > 1, let justPlayed, cards[0].id == justPlayed {
            let swap = 1 + rng.int(below: cards.count - 1)
            cards.swapAt(0, swap)
        }
        index = 0
        let card = cards[0]
        index = 1
        return card
    }
}
