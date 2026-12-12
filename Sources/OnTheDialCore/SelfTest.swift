import Foundation

public enum BuiltInSelfTest {
    /// Plays a scripted match through the state machine. Returns nil on success.
    public static func run() -> String? {
        let cards = (0..<24).map { SpectrumCard(id: "t\($0)", left: "Left \($0)", right: "Right \($0)") }
        var engine = GameEngine(cards: cards, seed: 7, firstTeam: .amber, winTarget: 10)
        if engine.score(.amber) != 0 || engine.score(.violet) != 1 {
            return "opening scores"
        }
        do {
            try play(&engine, kind: .miss, opponentCorrect: true)
            if engine.score(.amber) != 0 || engine.score(.violet) != 2 { return "round 1 scores" }
            try engine.continueAfterReveal()
            try play(&engine, kind: .bullseye, opponentCorrect: true)
            if engine.score(.amber) != 0 || engine.score(.violet) != 6 { return "round 2 scores" }
            if engine.state.catchUpPending { return "violet bullseye should not catch up" }
            try engine.continueAfterReveal()
            let catchCard = engine.state.round?.card.id
            try play(&engine, kind: .bullseye, opponentCorrect: false)
            if engine.score(.amber) != 4 || engine.score(.violet) != 6 { return "catch-up score" }
            if !engine.state.catchUpPending { return "catch-up not pending" }
            if engine.state.winner != nil { return "unexpected winner" }
            try engine.undo()
            if engine.score(.amber) != 0 || engine.score(.violet) != 6 { return "undo scores" }
            if engine.state.phase != .opponentCall { return "undo phase \(engine.state.phase)" }
            if engine.state.catchUpPending { return "undo left catch-up set" }
            if engine.state.round?.card.id != catchCard { return "undo left the round" }
            try engine.undo()
            if engine.state.phase != .teamGuess { return "undo did not return to the guess" }
            try engine.lockIn()
            try engine.call(.left)
            if !engine.state.catchUpPending { return "replayed catch-up missing" }
            if !engine.state.catchUpPending { return "replayed catch-up missing" }
            try engine.continueAfterReveal()
            try play(&engine, kind: .bullseye, opponentCorrect: false)
            if engine.score(.amber) != 8 || engine.score(.violet) != 6 { return "second bullseye" }
            if engine.state.catchUpPending { return "should be ahead" }
            try engine.continueAfterReveal()
            try play(&engine, kind: .bullseye, opponentCorrect: true)
            if engine.state.winner != .violet { return "violet should win" }
            if engine.score(.violet) != 10 || engine.score(.amber) != 8 { return "final scores" }
            try engine.undo()
            if engine.state.winner != nil { return "undo did not clear the win" }
            if engine.state.phase != .opponentCall { return "win undo phase" }
            if engine.score(.amber) != 8 || engine.score(.violet) != 6 { return "scores after win undo" }
            try engine.call(.left)
            if engine.state.winner != .violet { return "replayed win" }
        } catch {
            return "threw \(error)"
        }

        if let tieProblem = suddenDeathCheck() { return tieProblem }
        if let deckProblem = deckCheck() { return deckProblem }
        return nil
    }

    private enum Kind { case bullseye, miss }

    private static func play(_ engine: inout GameEngine, kind: Kind, opponentCorrect: Bool) throws {
        if engine.state.phase == .setup {
            try engine.startGame()
        }
        guard engine.state.phase == .lookAway else { throw GameError.wrongPhase(engine.state.phase) }
        try engine.showTarget()
        try engine.hideTarget()
        guard let layout = engine.state.round?.layout else { throw GameError.noRound }
        let needle: Double
        switch kind {
        case .bullseye:
            needle = min(1, max(0, layout.center))
        case .miss:
            if layout.points(at: 1) == 0 {
                needle = 1
            } else if layout.points(at: 0) == 0 {
                needle = 0
            } else {
                needle = 0
            }
        }
        try engine.setNeedle(needle)
        try engine.setClue("scripted")
        try engine.lockIn()
        let side = Scoring.correctSide(needle: needle, center: layout.center)
        let call: Side
        if let side {
            call = opponentCorrect ? side : side.other
        } else {
            call = .left
        }
        try engine.call(call)
    }

    private static func suddenDeathCheck() -> String? {
        let cards = (0..<12).map { SpectrumCard(id: "s\($0)", left: "L\($0)", right: "R\($0)") }
        var engine = GameEngine(cards: cards, seed: 3, firstTeam: .amber, winTarget: 4)
        do {
            // Amber scores 2, violet wrong: 2-1
            try scriptBand(&engine, band: 2, opponentCorrect: false)
            // Violet scores 2, amber wrong: 2-3
            try engine.continueAfterReveal()
            try scriptBand(&engine, band: 2, opponentCorrect: false)
            // Amber scores 2, violet correct: 4-4 tie
            try engine.continueAfterReveal()
            try scriptBand(&engine, band: 2, opponentCorrect: true)
            if engine.score(.amber) != 4 || engine.score(.violet) != 4 { return "tie scores" }
            if engine.state.winner != nil { return "tie should not crown a winner" }
            if engine.state.suddenDeath == nil { return "sudden death missing" }
            if engine.state.nextTeam != .violet { return "violet should open sudden death" }
            // Both sudden-death turns miss with a wrong call. Still tied, so another cycle.
            try engine.continueAfterReveal()
            try scriptBand(&engine, band: 0, opponentCorrect: false)
            if engine.state.phase == .gameOver { return "sudden death ended after one team" }
            try engine.continueAfterReveal()
            try scriptBand(&engine, band: 0, opponentCorrect: false)
            if engine.score(.amber) != 4 || engine.score(.violet) != 4 { return "sudden death scores drifted" }
            if engine.state.winner != nil { return "still tied, no winner yet" }
            if engine.state.suddenDeath?.openedBy != .amber { return "sudden death lead should swap" }
        } catch {
            return "sudden death threw \(error)"
        }
        return nil
    }

    /// An on-dial needle for `band`. Outer bands clipped off a rim are skipped.
    private static func needle(on layout: TargetLayout, band: Int) -> Double {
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
            if upper - lower > 1e-6 {
                let mid = (lower + upper) / 2
                if layout.points(at: mid) == band { return mid }
            }
        }
        return min(1, max(0, layout.center))
    }

    private static func scriptBand(_ engine: inout GameEngine, band: Int, opponentCorrect: Bool) throws {
        if engine.state.phase == .setup { try engine.startGame() }
        try engine.showTarget()
        try engine.hideTarget()
        guard let layout = engine.state.round?.layout else { throw GameError.noRound }
        let needle = needle(on: layout, band: band)
        try engine.setNeedle(needle)
        try engine.lockIn()
        let side = Scoring.correctSide(needle: needle, center: layout.center) ?? .left
        try engine.call(opponentCorrect ? side : side.other)
    }

    private static func deckCheck() -> String? {
        let cards = (0..<4).map { SpectrumCard(id: "d\($0)", left: "A\($0)", right: "B\($0)") }
        var engine = GameEngine(cards: cards, seed: 11, firstTeam: .amber, winTarget: 50)
        var seen: [String] = []
        do {
            for _ in 0..<4 {
                if engine.state.phase == .setup { try engine.startGame() }
                else { try engine.continueAfterReveal() }
                guard let id = engine.state.round?.card.id else { return "missing card" }
                seen.append(id)
                try engine.showTarget()
                try engine.hideTarget()
                try engine.setNeedle(0.5)
                try engine.lockIn()
                try engine.call(.left)
            }
            if Set(seen).count != 4 { return "repeat inside a pass" }
            let before = engine.state.deck.cards.map(\.id)
            try engine.continueAfterReveal()
            if engine.state.deck.index != 1 { return "index after reshuffle" }
            let after = engine.state.deck.cards.map(\.id)
            if Set(after) != Set(before) { return "reshuffle dropped a card" }
            try engine.undo()
            if engine.state.phase != .reveal { return "reshuffle undo phase" }
            if engine.state.deck.index != 1 { return "undo rewound the deck" }
            if Set(engine.state.deck.cards.map(\.id)) != Set(before) { return "undo dropped a card" }
        } catch {
            return "deck threw \(error)"
        }
        return nil
    }
}
