import XCTest
@testable import OnTheDialCore

final class CardTests: XCTestCase {
    func testValidatorCatchesDuplicatesCaseWhitespaceAndReversals() {
        let ok = [
            SpectrumCard(id: "a", left: "Moss", right: "Marble"),
            SpectrumCard(id: "b", left: "Whisper", right: "Thunder")
        ]
        XCTAssertNoThrow(try CardValidation.validate(ok, minimumCount: 2))

        let reversed = ok + [SpectrumCard(id: "c", left: "Thunder", right: "Whisper")]
        XCTAssertThrowsError(try CardValidation.validate(reversed, minimumCount: nil))

        let cased = ok + [SpectrumCard(id: "d", left: "  moss ", right: "MARBLE")]
        XCTAssertThrowsError(try CardValidation.validate(cased, minimumCount: nil))

        let empty = [SpectrumCard(id: "e", left: "   ", right: "Something")]
        XCTAssertThrowsError(try CardValidation.validate(empty, minimumCount: nil))

        let same = [SpectrumCard(id: "f", left: "Same", right: "same")]
        XCTAssertThrowsError(try CardValidation.validate(same, minimumCount: nil))

        let long = [SpectrumCard(id: "g", left: String(repeating: "a", count: 49), right: "Short")]
        XCTAssertThrowsError(try CardValidation.validate(long, minimumCount: nil))

        let banned = [SpectrumCard(id: "h", left: "WaveLength clue", right: "Other")]
        XCTAssertThrowsError(try CardValidation.validate(banned, minimumCount: nil))

        let badArticle = [SpectrumCard(id: "i", left: "A apple", right: "An banana")]
        XCTAssertThrowsError(try CardValidation.validate(badArticle, minimumCount: nil))
        XCTAssertTrue(CardValidation.articleAgrees("An apple"))
        XCTAssertTrue(CardValidation.articleAgrees("A banana"))
        XCTAssertTrue(CardValidation.articleAgrees("An hour"))
        XCTAssertFalse(CardValidation.articleAgrees("A hour"))

        let crowded = (0..<20).map { SpectrumCard(id: "w\($0)", left: "Quiet \($0)", right: "Other \($0)") }
        XCTAssertThrowsError(try CardValidation.validate(crowded, minimumCount: nil, enforceFirstWordCap: true))

        let shaped = (0..<30).map { SpectrumCard(id: "s\($0)", left: "Alpha plate", right: "Zebra \($0)") }
        XCTAssertThrowsError(try CardValidation.validate(shaped, minimumCount: nil, enforceShapeCap: true))

        let prefixed = (0..<10).map { SpectrumCard(id: "p\($0)", left: "Item\($0)", right: "Item\($0) kind\($0)") }
        XCTAssertEqual(CardValidation.prefixPairCount(prefixed), 10)
        XCTAssertThrowsError(try CardValidation.validate(prefixed, minimumCount: nil, enforceShapeCap: true))

        XCTAssertThrowsError(try CardValidation.validate(ok, minimumCount: 3))
    }

    func testBundledPacks() throws {
        let family = try BundledCards.family()
        let spicy = try BundledCards.spicy()
        print("FAMILY_COUNT \(family.count)")
        print("SPICY_COUNT \(spicy.count)")
        try CardValidation.validate(
            family,
            minimumCount: 1000,
            maximumWords: 3,
            enforceFirstWordCap: true,
            enforceShapeCap: true
        )
        try CardValidation.validate(spicy, minimumCount: 40, enforceFirstWordCap: true)
        try CardValidation.validate(family + spicy, minimumCount: 1040)
        for card in family {
            XCTAssertLessThanOrEqual(CardValidation.words(card.left).count, 3, card.left)
            XCTAssertLessThanOrEqual(CardValidation.words(card.right).count, 3, card.right)
        }
        for card in family + spicy {
            XCTAssertFalse(card.left.trimmingCharacters(in: .whitespaces).isEmpty)
            XCTAssertFalse(card.right.trimmingCharacters(in: .whitespaces).isEmpty)
            XCTAssertLessThanOrEqual(card.left.count, CardValidation.maximumEndLength)
            XCTAssertLessThanOrEqual(card.right.count, CardValidation.maximumEndLength)
        }
        let familyIDs = Set(family.map(\.id))
        let spicyIDs = Set(spicy.map(\.id))
        XCTAssertEqual(familyIDs.count, family.count)
        XCTAssertEqual(spicyIDs.count, spicy.count)
        XCTAssertTrue(familyIDs.isDisjoint(with: spicyIDs))
    }

    func testShuffleHasNoRepeatsUntilExhaustedThenRestarts() {
        let cards = (0..<12).map { SpectrumCard(id: "k\($0)", left: "L\($0)", right: "R\($0)") }
        var deck = DeckState(cards: cards, index: 0)
        var rng = SeededRNG(seed: 42)
        deck.shuffle(using: &rng)
        var first: [String] = []
        for _ in 0..<12 {
            first.append(deck.drawNext(using: &rng).id)
        }
        XCTAssertEqual(Set(first).count, 12)
        XCTAssertEqual(deck.index, 12)
        let second = deck.drawNext(using: &rng)
        XCTAssertTrue(first.contains(second.id))
        XCTAssertEqual(deck.index, 1)
        var rest = [second.id]
        for _ in 0..<11 {
            rest.append(deck.drawNext(using: &rng).id)
        }
        XCTAssertEqual(Set(rest).count, 12)
    }

    func testDeckOrderIsStableForASeedAndRoundTrips() throws {
        let cards = (0..<8).map { SpectrumCard(id: "p\($0)", left: "A\($0)", right: "B\($0)") }
        let first = GameEngine(cards: cards, seed: 1234, shuffle: true)
        let second = GameEngine(cards: cards, seed: 1234, shuffle: true)
        XCTAssertEqual(first.state.deck.cards.map(\.id), second.state.deck.cards.map(\.id))

        let data = try JSONEncoder().encode(first.state.deck)
        let decoded = try JSONDecoder().decode(DeckState.self, from: data)
        XCTAssertEqual(decoded, first.state.deck)

        var restored = GameEngine(
            orderedCards: decoded.cards,
            index: 3,
            rng: first.state.rng,
            seed: 1234
        )
        XCTAssertEqual(restored.state.deck.index, 3)
        let upcoming = restored.state.deck.cards[3].id
        try restored.startGame()
        XCTAssertEqual(restored.state.round?.card.id, upcoming)
    }
}
