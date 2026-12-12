import Foundation
import XCTest
@testable import OnTheDialCore

final class RulesTests: XCTestCase {
    private func cards(_ count: Int = 30) -> [SpectrumCard] {
        (0..<count).map { SpectrumCard(id: "c\($0)", left: "Left \($0)", right: "Right \($0)") }
    }

    private func engine(
        target: Int = 10,
        seed: UInt64 = 1,
        first: TeamID = .amber,
        count: Int = 40
    ) -> GameEngine {
        GameEngine(cards: cards(count), seed: seed, firstTeam: first, winTarget: target)
    }

    private func needle(_ layout: TargetLayout, _ kind: String) -> Double {
        let band = Int(kind) ?? -1
        if let spot = visibleScore(layout, band) {
            return spot
        }
        XCTFail("no on-dial point scores \(kind)")
        return min(1, max(0, layout.center))
    }

    /// A point on the dial that scores `band`, including when outer bands are clipped off a rim.
    private func visibleScore(_ layout: TargetLayout, _ band: Int) -> Double? {
        if band == 4 {
            let onDial = min(1, max(0, layout.center))
            if layout.points(at: onDial) == 4 { return onDial }
        }
        if band == 0 {
            if layout.points(at: 0) == 0 { return 0 }
            if layout.points(at: 1) == 0 { return 1 }
        }
        for slice in layout.bands where slice.points == band {
            let lower = max(0, slice.lower)
            let upper = min(1, slice.upper)
            guard upper - lower > 1e-6 else { continue }
            let mid = (lower + upper) / 2
            if layout.points(at: mid) == band { return mid }
        }
        return nil
    }

    @discardableResult
    private func play(
        _ engine: inout GameEngine,
        kind: String,
        opponentCorrect: Bool,
        clue: String = ""
    ) throws -> RoundPoints {
        if engine.state.phase == .setup {
            try engine.startGame()
        } else if engine.state.phase == .reveal {
            try engine.continueAfterReveal()
        }
        XCTAssertEqual(engine.state.phase, .lookAway)
        try engine.showTarget()
        try engine.setClue(clue)
        try engine.hideTarget()
        guard let layout = engine.state.round?.layout else {
            throw GameError.noRound
        }
        let spot = needle(layout, kind)
        try engine.setNeedle(spot)
        try engine.lockIn()
        let side = Scoring.correctSide(needle: spot, center: layout.center) ?? .left
        let call: Side = opponentCorrect ? side : side.other
        try engine.call(call)
        return engine.state.round?.points ?? RoundPoints(active: -1, opponent: -1, correctSide: nil)
    }

    func testOpeningBonusGoesToTheTeamThatGoesSecond() {
        let amberFirst = engine(first: .amber)
        XCTAssertEqual(amberFirst.score(.amber), 0)
        XCTAssertEqual(amberFirst.score(.violet), 1)
        let violetFirst = engine(first: .violet)
        XCTAssertEqual(violetFirst.score(.violet), 0)
        XCTAssertEqual(violetFirst.score(.amber), 1)
    }

    func testBandGeometryFitsAndOrders() {
        let samples = [DialProportions.halfWidth, 0.5, 1 - DialProportions.halfWidth]
        for center in samples {
            let layout = DialProportions.layout(center: center)
            XCTAssertGreaterThanOrEqual(layout.edges[0], 0)
            XCTAssertLessThanOrEqual(layout.edges[5], 1)
            XCTAssertEqual(layout.bands.map(\.points), [2, 3, 4, 3, 2])
            for index in 0..<5 {
                XCTAssertEqual(layout.bands[index].lower, layout.edges[index], accuracy: 1e-12)
                XCTAssertEqual(layout.bands[index].upper, layout.edges[index + 1], accuracy: 1e-12)
                XCTAssertGreaterThan(layout.bands[index].upper, layout.bands[index].lower)
            }
            let mid4 = (layout.edges[2] + layout.edges[3]) / 2
            XCTAssertEqual(layout.center, mid4, accuracy: 1e-12)
            XCTAssertEqual(layout.points(at: mid4), 4)
        }
    }

    func testRandomCentersAlwaysFit() {
        var rng = SeededRNG(seed: 99)
        var lowest = 1.0
        var highest = 0.0
        for _ in 0..<4000 {
            let center = DialProportions.randomCenter(using: &rng)
            lowest = min(lowest, center)
            highest = max(highest, center)
            let layout = DialProportions.layout(center: center)
            XCTAssertGreaterThanOrEqual(center, 0)
            XCTAssertLessThanOrEqual(center, 1)
            XCTAssertEqual(layout.points(at: min(1, max(0, layout.center))), 4)
            for band in layout.visibleBands {
                XCTAssertGreaterThanOrEqual(band.lower, 0)
                XCTAssertLessThanOrEqual(band.upper, 1)
                XCTAssertGreaterThan(band.upper, band.lower)
            }
        }
        XCTAssertLessThan(lowest, 0.01)
        XCTAssertGreaterThan(highest, 0.99)
    }

    func testEdgeTargetsScoreFourAndDoNotWrap() {
        struct FixedUnit: DialRandomSource {
            var value: Double
            mutating func nextUnit() -> Double { value }
        }
        var zero = FixedUnit(value: 0)
        var top = FixedUnit(value: (9007199254740992 - 1) / 9007199254740992)
        XCTAssertEqual(DialProportions.randomCenter(using: &zero), 0, accuracy: 1e-12)
        XCTAssertEqual(DialProportions.randomCenter(using: &top), 1, accuracy: 1e-9)
        XCTAssertEqual(DialProportions.randomCenter(unit: 0), 0)
        XCTAssertEqual(DialProportions.randomCenter(unit: 1), 1)
        XCTAssertEqual(DialProportions.randomCenter(unit: .nan), 0)

        let left = DialProportions.layout(center: 0)
        XCTAssertEqual(left.center, 0, accuracy: 1e-12)
        XCTAssertLessThan(left.edges[0], 0)
        XCTAssertEqual(left.points(at: 0), 4)
        XCTAssertEqual(left.points(at: left.edges[3]), 4)
        XCTAssertEqual(left.points(at: (left.edges[3] + left.edges[4]) / 2), 3)
        XCTAssertEqual(left.points(at: (left.edges[4] + left.edges[5]) / 2), 2)
        XCTAssertEqual(left.points(at: left.edges[5]), 2)
        XCTAssertEqual(left.points(at: left.edges[5] + 0.01), 0)
        XCTAssertEqual(left.points(at: 1), 0)
        XCTAssertEqual(left.points(at: .nan), 0)
        let leftVisible = left.visibleBands
        XCTAssertEqual(leftVisible.first?.points, 4)
        XCTAssertEqual(leftVisible.first?.lower ?? -1, 0, accuracy: 1e-12)
        XCTAssertTrue(leftVisible.allSatisfy { $0.lower >= 0 && $0.upper <= 1 })
        XCTAssertFalse(leftVisible.contains { $0.points == 2 && $0.lower < 0.01 && $0.upper < left.edges[3] })
        let leftScore = Scoring.evaluate(needle: 0, layout: left, call: .right)
        XCTAssertEqual(leftScore.active, 4)
        XCTAssertEqual(leftScore.opponent, 0)
        let leftThree = Scoring.evaluate(
            needle: (left.edges[3] + left.edges[4]) / 2,
            layout: left,
            call: .left
        )
        XCTAssertEqual(leftThree.active, 3)
        XCTAssertEqual(leftThree.opponent, 1)
        XCTAssertEqual(leftThree.correctSide, .left)

        let right = DialProportions.layout(center: 1)
        XCTAssertEqual(right.center, 1, accuracy: 1e-12)
        XCTAssertGreaterThan(right.edges[5], 1)
        XCTAssertEqual(right.points(at: 1), 4)
        XCTAssertEqual(right.points(at: right.edges[2]), 4)
        XCTAssertEqual(right.points(at: (right.edges[1] + right.edges[2]) / 2), 3)
        XCTAssertEqual(right.points(at: (right.edges[0] + right.edges[1]) / 2), 2)
        XCTAssertEqual(right.points(at: 0), 0)
        XCTAssertEqual(right.points(at: right.edges[0] - 0.01), 0)
        let rightVisible = right.visibleBands
        XCTAssertEqual(rightVisible.last?.points, 4)
        XCTAssertEqual(rightVisible.last?.upper ?? -1, 1, accuracy: 1e-12)
        let rightScore = Scoring.evaluate(needle: 1, layout: right, call: .left)
        XCTAssertEqual(rightScore.active, 4)
        XCTAssertEqual(rightScore.opponent, 0)
    }

    func testBoundariesAwardTheBetterScore() {
        let layout = DialProportions.layout(center: 0.5)
        XCTAssertEqual(layout.points(at: layout.edges[0]), 2)
        XCTAssertEqual(layout.points(at: layout.edges[0] - 0.01), 0)
        XCTAssertEqual(layout.points(at: (layout.edges[0] + layout.edges[1]) / 2), 2)
        XCTAssertEqual(layout.points(at: layout.edges[1]), 3)
        XCTAssertEqual(layout.points(at: (layout.edges[1] + layout.edges[2]) / 2), 3)
        XCTAssertEqual(layout.points(at: layout.edges[2]), 4)
        XCTAssertEqual(layout.points(at: layout.center), 4)
        XCTAssertEqual(layout.points(at: layout.edges[3]), 4)
        XCTAssertEqual(layout.points(at: (layout.edges[3] + layout.edges[4]) / 2), 3)
        XCTAssertEqual(layout.points(at: layout.edges[4]), 3)
        XCTAssertEqual(layout.points(at: (layout.edges[4] + layout.edges[5]) / 2), 2)
        XCTAssertEqual(layout.points(at: layout.edges[5]), 2)
        XCTAssertEqual(layout.points(at: layout.edges[5] + 0.01), 0)
    }

    func testDialExtremes() {
        let left = DialProportions.layout(center: DialProportions.halfWidth)
        XCTAssertEqual(left.edges[0], 0, accuracy: 1e-9)
        XCTAssertEqual(left.points(at: 0), 2)
        XCTAssertEqual(left.points(at: 1), 0)
        XCTAssertEqual(Scoring.correctSide(needle: 0, center: left.center), .right)
        XCTAssertEqual(Scoring.correctSide(needle: 1, center: left.center), .left)

        let right = DialProportions.layout(center: 1 - DialProportions.halfWidth)
        XCTAssertEqual(right.edges[5], 1, accuracy: 1e-9)
        XCTAssertEqual(right.points(at: 1), 2)
        XCTAssertEqual(right.points(at: 0), 0)

        let scored = Scoring.evaluate(needle: 0, layout: left, call: .right)
        XCTAssertEqual(scored.active, 2)
        XCTAssertEqual(scored.opponent, 1)
        let wrong = Scoring.evaluate(needle: 0, layout: left, call: .left)
        XCTAssertEqual(wrong.opponent, 0)
    }

    func testBullseyeSuppressesOpponentEvenOnTheEdge() {
        let layout = DialProportions.layout(center: 0.5)
        let onEdge = Scoring.evaluate(needle: layout.edges[2], layout: layout, call: .right)
        XCTAssertEqual(onEdge.active, 4)
        XCTAssertEqual(onEdge.opponent, 0)
        XCTAssertEqual(onEdge.correctSide, .right)

        let center = Scoring.evaluate(needle: layout.center, layout: layout, call: .left)
        XCTAssertEqual(center.active, 4)
        XCTAssertEqual(center.opponent, 0)
        XCTAssertNil(center.correctSide)

        let three = Scoring.evaluate(needle: (layout.edges[3] + layout.edges[4]) / 2, layout: layout, call: .left)
        XCTAssertEqual(three.active, 3)
        XCTAssertEqual(three.correctSide, .left)
        XCTAssertEqual(three.opponent, 1)
    }

    func testActiveScoresAndOpponentPoint() throws {
        var game = engine(target: 20)
        let four = try play(&game, kind: "4", opponentCorrect: true)
        XCTAssertEqual(four.active, 4)
        XCTAssertEqual(four.opponent, 0)
        XCTAssertEqual(game.score(.amber), 4)
        XCTAssertEqual(game.score(.violet), 1)

        let three = try play(&game, kind: "3", opponentCorrect: true)
        XCTAssertEqual(three.active, 3)
        XCTAssertEqual(three.opponent, 1)

        let two = try play(&game, kind: "2", opponentCorrect: false)
        XCTAssertEqual(two.active, 2)
        XCTAssertEqual(two.opponent, 0)

        let miss = try play(&game, kind: "0", opponentCorrect: true)
        XCTAssertEqual(miss.active, 0)
        XCTAssertEqual(miss.opponent, 1)
    }

    func testFourThatMerelyTiesDoesNotCatchUp() throws {
        var game = engine(target: 10)
        // Drive violet to 5 and amber to 1, then amber scores 4 to tie at 5.
        try play(&game, kind: "0", opponentCorrect: true) // 0-2
        try play(&game, kind: "2", opponentCorrect: false) // violet active: 0-4
        try play(&game, kind: "0", opponentCorrect: true) // 0-5
        try play(&game, kind: "0", opponentCorrect: false) // violet miss: 0-5
        try play(&game, kind: "4", opponentCorrect: false) // amber 4-5, behind
        XCTAssertTrue(game.state.catchUpPending)
        try play(&game, kind: "0", opponentCorrect: false) // amber catch-up miss, violet wrong: 4-5
        XCTAssertFalse(game.state.catchUpPending)
        // Get to a clean 4-vs-4 from a 4: amber is at 4, violet at 5.
        // Amber scores nothing more; set up violet to 8 and amber to 4, then amber +4 ties at 8.
        try play(&game, kind: "3", opponentCorrect: false) // violet 4-8
        XCTAssertEqual(game.score(.amber), 4)
        XCTAssertEqual(game.score(.violet), 8)
        try play(&game, kind: "4", opponentCorrect: false) // amber 8-8
        XCTAssertEqual(game.score(.amber), 8)
        XCTAssertEqual(game.score(.violet), 8)
        XCTAssertFalse(game.state.catchUpPending)
        XCTAssertNil(game.state.winner)
        XCTAssertNil(game.state.suddenDeath)
    }

    func testCatchUpChainAndWin() throws {
        var game = engine(target: 10)
        // Build violet 9, amber 0, then three amber bullseyes: 4 (behind), 8 (behind), 12 (win).
        for _ in 0..<8 {
            try play(&game, kind: "0", opponentCorrect: true) // amber miss, violet +1
            try play(&game, kind: "0", opponentCorrect: false) // violet miss, amber wrong
        }
        XCTAssertEqual(game.score(.amber), 0)
        XCTAssertEqual(game.score(.violet), 9)
        try play(&game, kind: "4", opponentCorrect: true)
        XCTAssertEqual(game.score(.amber), 4)
        XCTAssertEqual(game.score(.violet), 9)
        XCTAssertTrue(game.state.catchUpPending)
        XCTAssertEqual(game.state.nextTeam, .amber)
        try play(&game, kind: "4", opponentCorrect: true)
        XCTAssertEqual(game.score(.amber), 8)
        XCTAssertTrue(game.state.catchUpPending)
        try play(&game, kind: "4", opponentCorrect: true)
        XCTAssertEqual(game.score(.amber), 12)
        XCTAssertEqual(game.score(.violet), 9)
        XCTAssertEqual(game.state.winner, .amber)
        XCTAssertEqual(game.state.phase, .gameOver)
        XCTAssertFalse(game.state.catchUpPending)
    }

    func testOpponentPointWinsAndBothCrossingTarget() throws {
        var game = engine(target: 10)
        try tieAtNineAmberToPlay(&game)
        XCTAssertEqual(game.state.nextTeam, .amber)
        try play(&game, kind: "0", opponentCorrect: true)
        XCTAssertEqual(game.score(.amber), 9)
        XCTAssertEqual(game.score(.violet), 10)
        XCTAssertEqual(game.state.winner, .violet)

        var both = engine(target: 10, seed: 2)
        try tieAtNineAmberToPlay(&both)
        try play(&both, kind: "2", opponentCorrect: true)
        XCTAssertEqual(both.score(.amber), 11)
        XCTAssertEqual(both.score(.violet), 10)
        XCTAssertEqual(both.state.winner, .amber)
        XCTAssertNil(both.state.suddenDeath)
    }

    func testSimultaneousTargetEntersSuddenDeath() throws {
        var game = engine(target: 10, seed: 5)
        try play(&game, kind: "3", opponentCorrect: false) // 3-1
        try play(&game, kind: "3", opponentCorrect: false) // 3-4
        try play(&game, kind: "3", opponentCorrect: false) // 6-4
        try play(&game, kind: "3", opponentCorrect: false) // 6-7
        try play(&game, kind: "2", opponentCorrect: false) // 8-7
        try play(&game, kind: "2", opponentCorrect: false) // 8-9, amber next
        XCTAssertEqual(game.score(.amber), 8)
        XCTAssertEqual(game.score(.violet), 9)
        XCTAssertEqual(game.state.nextTeam, .amber)
        try play(&game, kind: "2", opponentCorrect: true)
        XCTAssertEqual(game.score(.amber), 10)
        XCTAssertEqual(game.score(.violet), 10)
        XCTAssertNil(game.state.winner)
        XCTAssertEqual(game.state.suddenDeath?.queue, [.violet, .amber])
        XCTAssertEqual(game.state.nextTeam, .violet)

        try play(&game, kind: "0", opponentCorrect: false)
        XCTAssertNotEqual(game.state.phase, .gameOver)
        XCTAssertNil(game.state.winner)
        try play(&game, kind: "4", opponentCorrect: true)
        XCTAssertEqual(game.score(.amber), 14)
        XCTAssertEqual(game.score(.violet), 10)
        XCTAssertEqual(game.state.winner, .amber)
    }

    func testSuddenDeathRepeatsWhenTheCycleStaysTied() throws {
        var game = engine(target: 4, seed: 3)
        try play(&game, kind: "2", opponentCorrect: false) // 2-1
        try play(&game, kind: "2", opponentCorrect: false) // 2-3
        try play(&game, kind: "2", opponentCorrect: true) // 4-4
        XCTAssertEqual(game.state.suddenDeath?.openedBy, .violet)
        try play(&game, kind: "0", opponentCorrect: false)
        XCTAssertNil(game.state.winner)
        try play(&game, kind: "0", opponentCorrect: false)
        XCTAssertEqual(game.score(.amber), 4)
        XCTAssertEqual(game.score(.violet), 4)
        XCTAssertNil(game.state.winner)
        XCTAssertEqual(game.state.suddenDeath?.openedBy, .amber)
        XCTAssertEqual(game.state.suddenDeath?.queue.count, 2)
    }

    func testSuddenDeathCountsTheSidePoint() throws {
        var game = engine(target: 4, seed: 8)
        try play(&game, kind: "2", opponentCorrect: false)
        try play(&game, kind: "2", opponentCorrect: false)
        try play(&game, kind: "2", opponentCorrect: true) // 4-4, violet opens
        // Violet scores 2, amber wrong: 4-6, then amber still plays.
        try play(&game, kind: "2", opponentCorrect: false)
        XCTAssertNil(game.state.winner)
        XCTAssertEqual(game.score(.violet), 6)
        // Amber misses, violet calls correctly: violet's side point counts.
        try play(&game, kind: "0", opponentCorrect: true)
        XCTAssertEqual(game.score(.amber), 4)
        XCTAssertEqual(game.score(.violet), 7)
        XCTAssertEqual(game.state.winner, .violet)
    }

    func testUndoStepsBackAPhaseAndKeepsTheCardHidden() throws {
        var game = engine(target: 30, seed: 12)
        try play(&game, kind: "2", opponentCorrect: true, clue: "first")
        try play(&game, kind: "0", opponentCorrect: true, clue: "second")
        let dealt = game.state.deck.index
        let card = game.state.round?.card.id
        let needle = game.state.round?.needle
        XCTAssertEqual(game.state.phase, .reveal)
        try game.undo()
        XCTAssertEqual(game.state.phase, .opponentCall)
        XCTAssertNil(game.state.round?.call)
        XCTAssertNil(game.state.round?.points)
        XCTAssertEqual(game.state.round?.card.id, card)
        XCTAssertEqual(game.state.round?.needle, needle)
        XCTAssertEqual(game.state.history.count, 1)
        XCTAssertEqual(game.state.deck.index, dealt)
        try game.undo()
        XCTAssertEqual(game.state.phase, .teamGuess)
        XCTAssertEqual(game.state.round?.needle, needle)
        XCTAssertEqual(game.state.deck.index, dealt)
        try game.undo()
        XCTAssertEqual(game.state.phase, .reveal)
        XCTAssertEqual(game.state.history.count, 1)
        XCTAssertEqual(game.state.deck.index, dealt, "leaving the round spends the card")
        XCTAssertNotEqual(game.state.round?.card.id, card)
    }

    func testUndoAfterCatchUpAndAfterWin() throws {
        var game = engine(target: 10, seed: 15)
        for _ in 0..<4 {
            try play(&game, kind: "0", opponentCorrect: true)
            try play(&game, kind: "0", opponentCorrect: false)
        }
        XCTAssertEqual(game.score(.violet), 5)
        try play(&game, kind: "4", opponentCorrect: false) // 4-5 catch-up
        XCTAssertTrue(game.state.catchUpPending)
        let indexAfter = game.state.deck.index
        try play(&game, kind: "3", opponentCorrect: false) // catch-up turn scores 3: 7-5
        XCTAssertEqual(game.score(.amber), 7)
        XCTAssertFalse(game.state.catchUpPending)
        let played = game.state.round?.card.id
        try game.undo()
        XCTAssertEqual(game.score(.amber), 4)
        XCTAssertEqual(game.score(.violet), 5)
        XCTAssertEqual(game.state.phase, .opponentCall)
        XCTAssertEqual(game.state.activeTeam, .amber)
        XCTAssertEqual(game.state.round?.card.id, played)
        XCTAssertEqual(game.state.deck.index, indexAfter + 1)
        XCTAssertNil(game.state.winner)

        var clinch = engine(target: 4, seed: 17)
        try play(&clinch, kind: "4", opponentCorrect: true)
        XCTAssertEqual(clinch.state.winner, .amber)
        XCTAssertEqual(clinch.state.phase, .gameOver)
        let winningCard = clinch.state.round?.card.id
        try clinch.undo()
        XCTAssertNil(clinch.state.winner)
        XCTAssertEqual(clinch.state.phase, .opponentCall)
        XCTAssertEqual(clinch.score(.amber), 0)
        XCTAssertEqual(clinch.score(.violet), 1)
        XCTAssertEqual(clinch.state.round?.card.id, winningCard)
        try clinch.call(.left)
        XCTAssertEqual(clinch.state.winner, .amber)
    }

    func testMultipleUndosWalkBackEveryRound() throws {
        var game = engine(target: 30, seed: 21)
        try play(&game, kind: "2", opponentCorrect: false)
        try play(&game, kind: "3", opponentCorrect: true)
        try play(&game, kind: "0", opponentCorrect: true)
        XCTAssertEqual(game.state.history.count, 3)
        let dealt = game.state.deck.index
        try game.undo()
        XCTAssertEqual(game.state.phase, .opponentCall)
        XCTAssertEqual(game.state.history.count, 2)
        try game.undo()
        XCTAssertEqual(game.state.phase, .teamGuess)
        try game.undo()
        XCTAssertEqual(game.state.phase, .reveal)
        XCTAssertEqual(game.state.history.count, 2)
        XCTAssertEqual(game.state.deck.index, dealt)
    }

    func testDeckExhaustionReshuffleAndUndo() throws {
        var game = GameEngine(cards: cards(3), seed: 11, firstTeam: .amber, winTarget: 40)
        var firstPass: [String] = []
        for round in 0..<3 {
            try play(&game, kind: "0", opponentCorrect: false)
            firstPass.append(game.state.history[round].card.id)
        }
        XCTAssertEqual(Set(firstPass).count, 3)
        XCTAssertEqual(game.state.deck.index, 3)
        let order = game.state.deck.cards.map(\.id)
        try game.continueAfterReveal()
        XCTAssertEqual(game.state.deck.index, 1)
        XCTAssertEqual(Set(game.state.deck.cards.map(\.id)), Set(order))
        let reshuffled = game.state.deck.cards.map(\.id)
        try game.undo()
        XCTAssertEqual(game.state.phase, .reveal)
        XCTAssertEqual(game.state.deck.index, 1, "the reshuffle is not replayed")
        XCTAssertEqual(Set(game.state.deck.cards.map(\.id)), Set(order))
        _ = reshuffled
    }

    func testNewMatchKeepsDeckPosition() throws {
        var game = engine(target: 20, seed: 4)
        try play(&game, kind: "2", opponentCorrect: false)
        let index = game.state.deck.index
        let order = game.state.deck.cards.map(\.id)
        game.newMatch(firstTeam: .violet, winTarget: 8, names: [.amber: "Comets", .violet: "Meteors"])
        XCTAssertEqual(game.state.phase, .setup)
        XCTAssertEqual(game.score(.violet), 0)
        XCTAssertEqual(game.score(.amber), 1)
        XCTAssertEqual(game.state.deck.index, index)
        XCTAssertEqual(game.state.deck.cards.map(\.id), order)
        XCTAssertTrue(game.state.history.isEmpty)
        XCTAssertFalse(game.canUndo)
        XCTAssertEqual(game.state.name(.amber), "Comets")
    }

    func testIllegalTransitionsThrow() throws {
        var game = engine()
        XCTAssertThrowsError(try game.showTarget())
        XCTAssertThrowsError(try game.call(.left))
        try game.startGame()
        XCTAssertThrowsError(try game.lockIn())
        XCTAssertThrowsError(try game.setNeedle(0.2))
        try game.showTarget()
        XCTAssertThrowsError(try game.call(.right))
        try game.hideTarget()
        try game.setNeedle(1.4)
        XCTAssertEqual(game.state.round?.needle, 1)
        try game.setNeedle(-2)
        XCTAssertEqual(game.state.round?.needle, 0)
        XCTAssertThrowsError(try game.rename(.amber, to: "   "))
    }

    func testTargetOneEndsBeforeARound() throws {
        var game = engine(target: 1)
        try game.startGame()
        XCTAssertEqual(game.state.winner, .violet)
        XCTAssertEqual(game.state.phase, .gameOver)
        try game.undo()
        XCTAssertEqual(game.state.phase, .setup)
        XCTAssertNil(game.state.winner)
        XCTAssertEqual(game.score(.violet), 1)
    }

    func testRejectedSessionDoesNotTrustAWildDeckIndex() {
        var state = engine().state
        state.deck.index = -1
        XCTAssertFalse(state.deck.positionIsValid)
        XCTAssertFalse(state.isRestorable)
        state.deck.index = state.deck.cards.count + 3
        XCTAssertFalse(state.isRestorable)
        state.deck.index = 0
        state.scores[.amber] = -4
        XCTAssertFalse(state.isRestorable)
    }

    func testReshuffleDoesNotOpenWithTheCardJustPlayed() {
        let deck = cards(6)
        var repeats = 0
        for seed in 0..<40 {
            var game = GameEngine(cards: deck, seed: UInt64(seed), winTarget: 80)
            var last: String?
            for _ in 0..<12 {
                if game.state.phase == .setup { try? game.startGame() }
                else { try? game.continueAfterReveal() }
                let id = game.state.round?.card.id
                if let last, id == last { repeats += 1 }
                last = id
                try? game.showTarget()
                try? game.hideTarget()
                try? game.setNeedle(0.02)
                try? game.lockIn()
                try? game.call(.left)
            }
        }
        XCTAssertEqual(repeats, 0)
    }

    func testSelfTestPasses() {
        XCTAssertNil(BuiltInSelfTest.run())
    }

    func testSkipTopicIsOfferedOnlyWhileTheTopicIsShowing() {
        let phases: [Phase] = [.setup, .lookAway, .psychicPeek, .teamGuess, .opponentCall, .reveal, .gameOver]
        for phase in phases {
            let offered = GameEngine.skipTopicIsOffered(phase: phase, skipsLeft: 2)
            if phase == .psychicPeek {
                XCTAssertTrue(offered)
            } else {
                XCTAssertFalse(offered, "\(phase)")
            }
        }
        XCTAssertFalse(GameEngine.skipTopicIsOffered(phase: .psychicPeek, skipsLeft: 0))
        XCTAssertFalse(GameEngine.skipTopicIsOffered(phase: .psychicPeek, skipsLeft: -1))
    }

    func testSkipTopicCountsResetsAndDoesNotRepeat() throws {
        var game = engine(seed: 9, count: 8)
        try game.startGame()
        XCTAssertEqual(game.state.skipsLeft, 2)
        XCTAssertEqual(game.state.phase, .lookAway)
        XCTAssertFalse(game.canSkipTopic)
        let first = try XCTUnwrap(game.state.round).card.id
        try game.showTarget()
        XCTAssertTrue(game.canSkipTopic)
        try game.skipTopic()
        XCTAssertEqual(game.state.skipsLeft, 1)
        XCTAssertEqual(game.state.phase, .psychicPeek)
        XCTAssertTrue(game.canSkipTopic)
        let second = try XCTUnwrap(game.state.round).card.id
        XCTAssertNotEqual(second, first)
        try game.skipTopic()
        XCTAssertEqual(game.state.skipsLeft, 0)
        XCTAssertEqual(game.state.phase, .psychicPeek)
        XCTAssertFalse(game.canSkipTopic)
        let third = try XCTUnwrap(game.state.round).card.id
        XCTAssertNotEqual(third, first)
        XCTAssertNotEqual(third, second)
        XCTAssertThrowsError(try game.skipTopic()) { error in
            XCTAssertEqual(error as? GameError, .noSkips)
        }
        try game.hideTarget()
        try game.setNeedle(game.state.round!.layout.center)
        try game.lockIn()
        try game.call(.left)
        try game.continueAfterReveal()
        XCTAssertEqual(game.state.skipsLeft, 2)
        let next = try XCTUnwrap(game.state.round).card.id
        XCTAssertFalse([first, second, third].contains(next))
    }

    func testDialLayoutRoundTrip() {
        let width = 640.0
        let height = 380.0
        for step in 0...20 {
            let position = Double(step) / 20.0
            let point = DialLayout.point(position: position, width: width, height: height)
            let back = DialLayout.position(x: point.x, y: point.y, width: width, height: height)
            XCTAssertEqual(back, position, accuracy: 1e-6)
        }
    }

    func testDialSwipeMapsPhysicalDirectionSensitivityAndMomentum() {
        // Natural scrolling ON (inverted: true): negative scrollingDeltaY means fingers moved up -> clockwise (+)
        let upNatural = DialSwipe.delta(scrollingDeltaY: -26.0, inverted: true, precise: true, isMomentum: false)
        XCTAssertEqual(upNatural, 26.0 / DialSwipe.precisePointsPerFullSweep, accuracy: 1e-9)
        XCTAssertGreaterThan(upNatural, 0)

        let downNatural = DialSwipe.delta(scrollingDeltaY: 26.0, inverted: true, precise: true, isMomentum: false)
        XCTAssertEqual(downNatural, -26.0 / DialSwipe.precisePointsPerFullSweep, accuracy: 1e-9)
        XCTAssertLessThan(downNatural, 0)

        // Natural scrolling OFF (inverted: false): positive scrollingDeltaY means fingers moved up -> clockwise (+)
        let upStandard = DialSwipe.delta(scrollingDeltaY: 26.0, inverted: false, precise: true, isMomentum: false)
        XCTAssertEqual(upStandard, upNatural, accuracy: 1e-9)

        let downStandard = DialSwipe.delta(scrollingDeltaY: -26.0, inverted: false, precise: true, isMomentum: false)
        XCTAssertEqual(downStandard, downNatural, accuracy: 1e-9)

        // Momentum phase is damped cleanly
        let momentum = DialSwipe.delta(scrollingDeltaY: -26.0, inverted: true, precise: true, isMomentum: true)
        XCTAssertEqual(momentum, upNatural * DialSwipe.momentumDamping, accuracy: 1e-9)

        // Non-precise scroll wheel uses 3 degrees per notch
        let notched = DialSwipe.delta(scrollingDeltaY: 1.0, inverted: false, precise: false, isMomentum: false)
        XCTAssertEqual(notched, 3.0 / 180.0, accuracy: 1e-9)

        // Zero and non-finite deltas yield 0
        XCTAssertEqual(DialSwipe.delta(scrollingDeltaY: 0, inverted: true, precise: true, isMomentum: false), 0)
        XCTAssertEqual(DialSwipe.delta(scrollingDeltaY: .nan, inverted: true, precise: true, isMomentum: false), 0)
    }

    func testSetTeamColorSwapsDistinctColorsPersistsAndGuardsPhase() throws {
        var game = engine()
        XCTAssertEqual(game.state.color(.amber), .amber)
        XCTAssertEqual(game.state.color(.violet), .violet)

        try game.setTeamColor(.amber, to: .cobalt)
        XCTAssertEqual(game.state.color(.amber), .cobalt)
        XCTAssertEqual(game.state.color(.violet), .violet)

        // Picking opponent's color swaps so teams remain visually distinct
        try game.setTeamColor(.amber, to: .violet)
        XCTAssertEqual(game.state.color(.amber), .violet)
        XCTAssertEqual(game.state.color(.violet), .cobalt)

        // Colors persist across newMatch
        game.newMatch(firstTeam: .amber, winTarget: 10, names: game.state.teamNames)
        XCTAssertEqual(game.state.color(.amber), .violet)
        XCTAssertEqual(game.state.color(.violet), .cobalt)

        // Legacy GameState JSON without teamColors decodes with defaults
        let encoded = try JSONEncoder().encode(game.state)
        var raw = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        raw.removeValue(forKey: "teamColors")
        let stripped = try JSONSerialization.data(withJSONObject: raw)
        let decoded = try JSONDecoder().decode(GameState.self, from: stripped)
        XCTAssertEqual(decoded.color(.amber), .amber)
        XCTAssertEqual(decoded.color(.violet), .violet)

        // Locked once match starts
        try game.startGame()
        XCTAssertThrowsError(try game.setTeamColor(.amber, to: .emerald)) { error in
            XCTAssertEqual(error as? GameError, .wrongPhase(.lookAway))
        }
    }

    /// 3,3,3,3,3,2 with every side call wrong lands on 9-9 and amber to play.
    private func tieAtNineAmberToPlay(_ engine: inout GameEngine) throws {
        try play(&engine, kind: "3", opponentCorrect: false)
        try play(&engine, kind: "3", opponentCorrect: false)
        try play(&engine, kind: "3", opponentCorrect: false)
        try play(&engine, kind: "3", opponentCorrect: false)
        try play(&engine, kind: "3", opponentCorrect: false)
        try play(&engine, kind: "2", opponentCorrect: false)
        XCTAssertEqual(engine.score(.amber), 9)
        XCTAssertEqual(engine.score(.violet), 9)
        XCTAssertEqual(engine.state.nextTeam, .amber)
    }
}
