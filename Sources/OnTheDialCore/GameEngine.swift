import Foundation

public enum TeamID: String, Codable, Equatable, Sendable, CaseIterable, Hashable {
    case amber
    case violet

    public var other: TeamID { self == .amber ? .violet : .amber }
}

public enum Phase: String, Codable, Equatable, Sendable {
    case setup
    case lookAway
    case psychicPeek
    case teamGuess
    case opponentCall
    case reveal
    case gameOver
}

public struct RoundSnapshot: Codable, Equatable, Sendable {
    public var card: SpectrumCard
    public var layout: TargetLayout
    public var needle: Double
    public var clue: String
    public var call: Side?
    public var points: RoundPoints?
    public var isCatchUp: Bool
    public var isSuddenDeath: Bool

    public init(
        card: SpectrumCard,
        layout: TargetLayout,
        needle: Double,
        clue: String,
        call: Side?,
        points: RoundPoints?,
        isCatchUp: Bool,
        isSuddenDeath: Bool
    ) {
        self.card = card
        self.layout = layout
        self.needle = needle
        self.clue = clue
        self.call = call
        self.points = points
        self.isCatchUp = isCatchUp
        self.isSuddenDeath = isSuddenDeath
    }
}

public struct HistoryEntry: Codable, Equatable, Sendable, Identifiable {
    public var id: Int
    public var activeTeam: TeamID
    public var card: SpectrumCard
    public var clue: String
    public var needle: Double
    public var targetCenter: Double
    public var activePoints: Int
    public var call: Side
    public var opponentPoints: Int
    public var catchUpTriggered: Bool
    public var suddenDeath: Bool
    public var scoreAmber: Int
    public var scoreViolet: Int

    public init(
        id: Int,
        activeTeam: TeamID,
        card: SpectrumCard,
        clue: String,
        needle: Double,
        targetCenter: Double,
        activePoints: Int,
        call: Side,
        opponentPoints: Int,
        catchUpTriggered: Bool,
        suddenDeath: Bool,
        scoreAmber: Int,
        scoreViolet: Int
    ) {
        self.id = id
        self.activeTeam = activeTeam
        self.card = card
        self.clue = clue
        self.needle = needle
        self.targetCenter = targetCenter
        self.activePoints = activePoints
        self.call = call
        self.opponentPoints = opponentPoints
        self.catchUpTriggered = catchUpTriggered
        self.suddenDeath = suddenDeath
        self.scoreAmber = scoreAmber
        self.scoreViolet = scoreViolet
    }
}

public struct SuddenDeath: Codable, Equatable, Sendable {
    /// Teams that still owe a turn this cycle. The first entry plays next.
    public var queue: [TeamID]
    public var openedBy: TeamID

    public init(queue: [TeamID], openedBy: TeamID) {
        self.queue = queue
        self.openedBy = openedBy
    }
}

public struct GameState: Codable, Equatable, Sendable {
    public var teamNames: [TeamID: String]
    public var scores: [TeamID: Int]
    public var activeTeam: TeamID
    public var firstTeam: TeamID
    public var winTarget: Int
    public var phase: Phase
    public var spicyEnabled: Bool
    public var deck: DeckState
    public var rng: SeededRNG
    public var round: RoundSnapshot?
    public var history: [HistoryEntry]
    public var suddenDeath: SuddenDeath?
    public var nextTeam: TeamID?
    public var catchUpPending: Bool
    public var winner: TeamID?
    public var historyCounter: Int
    /// Skips remaining before the clue is given. Two at the start of each turn.
    public var skipsLeft: Int = 2
    /// Card ids already dealt or skipped in this match.
    public var seenCardIDs: [String] = []
    public var teamColors: [TeamID: TeamColor] = [.amber: .amber, .violet: .violet]

    public init(
        teamNames: [TeamID: String],
        scores: [TeamID: Int],
        activeTeam: TeamID,
        firstTeam: TeamID,
        winTarget: Int,
        phase: Phase,
        spicyEnabled: Bool,
        deck: DeckState,
        rng: SeededRNG,
        round: RoundSnapshot?,
        history: [HistoryEntry],
        suddenDeath: SuddenDeath?,
        nextTeam: TeamID?,
        catchUpPending: Bool,
        winner: TeamID?,
        historyCounter: Int,
        skipsLeft: Int = 2,
        seenCardIDs: [String] = [],
        teamColors: [TeamID: TeamColor] = [.amber: .amber, .violet: .violet]
    ) {
        self.teamNames = teamNames
        self.scores = scores
        self.activeTeam = activeTeam
        self.firstTeam = firstTeam
        self.winTarget = winTarget
        self.phase = phase
        self.spicyEnabled = spicyEnabled
        self.deck = deck
        self.rng = rng
        self.round = round
        self.history = history
        self.suddenDeath = suddenDeath
        self.nextTeam = nextTeam
        self.catchUpPending = catchUpPending
        self.winner = winner
        self.historyCounter = historyCounter
        self.skipsLeft = skipsLeft
        self.seenCardIDs = seenCardIDs
        self.teamColors = teamColors
    }

    private enum CodingKeys: String, CodingKey {
        case teamNames, scores, activeTeam, firstTeam, winTarget, phase, spicyEnabled
        case deck, rng, round, history, suddenDeath, nextTeam, catchUpPending, winner
        case historyCounter, skipsLeft, seenCardIDs, teamColors
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        teamNames = try container.decode([TeamID: String].self, forKey: .teamNames)
        scores = try container.decode([TeamID: Int].self, forKey: .scores)
        activeTeam = try container.decode(TeamID.self, forKey: .activeTeam)
        firstTeam = try container.decode(TeamID.self, forKey: .firstTeam)
        winTarget = try container.decode(Int.self, forKey: .winTarget)
        phase = try container.decode(Phase.self, forKey: .phase)
        spicyEnabled = try container.decode(Bool.self, forKey: .spicyEnabled)
        deck = try container.decode(DeckState.self, forKey: .deck)
        rng = try container.decode(SeededRNG.self, forKey: .rng)
        round = try container.decodeIfPresent(RoundSnapshot.self, forKey: .round)
        history = try container.decode([HistoryEntry].self, forKey: .history)
        suddenDeath = try container.decodeIfPresent(SuddenDeath.self, forKey: .suddenDeath)
        nextTeam = try container.decodeIfPresent(TeamID.self, forKey: .nextTeam)
        catchUpPending = try container.decode(Bool.self, forKey: .catchUpPending)
        winner = try container.decodeIfPresent(TeamID.self, forKey: .winner)
        historyCounter = try container.decode(Int.self, forKey: .historyCounter)
        skipsLeft = try container.decodeIfPresent(Int.self, forKey: .skipsLeft) ?? 2
        seenCardIDs = try container.decodeIfPresent([String].self, forKey: .seenCardIDs) ?? []
        teamColors = try container.decodeIfPresent([TeamID: TeamColor].self, forKey: .teamColors) ?? [.amber: .amber, .violet: .violet]
    }

    public func score(_ team: TeamID) -> Int { scores[team] ?? 0 }

    public func name(_ team: TeamID) -> String {
        teamNames[team] ?? team.rawValue
    }

    public func color(_ team: TeamID) -> TeamColor {
        teamColors[team] ?? TeamColor.defaultColor(for: team)
    }

    /// Whether a saved session can be dealt without reading off the deck.
    public var isRestorable: Bool {
        guard deck.positionIsValid else { return false }
        guard winTarget >= 1 else { return false }
        guard score(.amber) >= 0, score(.violet) >= 0 else { return false }
        guard score(.amber) < 1000, score(.violet) < 1000 else { return false }
        if winner != nil, phase != .gameOver { return false }
        switch phase {
        case .setup:
            if round != nil { return false }
        case .lookAway, .psychicPeek, .teamGuess, .opponentCall, .reveal, .gameOver:
            break
        }
        if phase != .setup, phase != .gameOver, round == nil { return false }
        if let needle = round?.needle, needle < 0 || needle > 1 { return false }
        if skipsLeft < 0 || skipsLeft > 2 { return false }
        return true
    }
}

public enum GameError: Error, Equatable, CustomStringConvertible {
    case wrongPhase(Phase)
    case noRound
    case emptyDeck
    case nothingToUndo
    case invalidName
    case invalidTarget
    case noSkips

    public var description: String {
        switch self {
        case .wrongPhase(let phase): return "wrong phase \(phase.rawValue)"
        case .noRound: return "no round"
        case .emptyDeck: return "empty deck"
        case .nothingToUndo: return "nothing to undo"
        case .invalidName: return "invalid name"
        case .invalidTarget: return "invalid target"
        case .noSkips: return "no skips"
        }
    }
}

/// A phase checkpoint. The deck and its random stream stay where they are,
/// so stepping back never redraws a target the table already saw.
public struct UndoMark: Codable, Equatable, Sendable {
    public var phase: Phase
    public var scores: [TeamID: Int]
    public var activeTeam: TeamID
    public var round: RoundSnapshot?
    public var history: [HistoryEntry]
    public var historyCounter: Int
    public var suddenDeath: SuddenDeath?
    public var nextTeam: TeamID?
    public var catchUpPending: Bool
    public var winner: TeamID?
    public var needle: Double

    public init(state: GameState) {
        phase = state.phase
        scores = state.scores
        activeTeam = state.activeTeam
        round = state.round
        history = state.history
        historyCounter = state.historyCounter
        suddenDeath = state.suddenDeath
        nextTeam = state.nextTeam
        catchUpPending = state.catchUpPending
        winner = state.winner
        needle = state.round?.needle ?? 0.5
    }
}

public struct GameEngine: Equatable, Sendable {
    public private(set) var state: GameState
    public private(set) var undoStack: [UndoMark]
    public let seed: UInt64
    /// When set, the next dealt target uses this centre and the pin is cleared.
    /// Nil keeps the uniform draw. Not part of the saved match.
    public var pinnedCenter: Double? = nil

    public static let undoCap = 40

    public init(
        cards: [SpectrumCard],
        seed: UInt64,
        firstTeam: TeamID = .amber,
        winTarget: Int = 10,
        spicyEnabled: Bool = false,
        names: [TeamID: String]? = nil,
        shuffle: Bool = true
    ) {
        precondition(!cards.isEmpty)
        var rng = SeededRNG(seed: seed)
        var deck = DeckState(cards: cards, index: 0)
        if shuffle {
            deck.shuffle(using: &rng)
        }
        self.seed = seed
        self.undoStack = []
        self.state = GameState(
            teamNames: names ?? [.amber: "Amber", .violet: "Violet"],
            scores: GameEngine.openingScores(first: firstTeam),
            activeTeam: firstTeam,
            firstTeam: firstTeam,
            winTarget: max(1, winTarget),
            phase: .setup,
            spicyEnabled: spicyEnabled,
            deck: deck,
            rng: rng,
            round: nil,
            history: [],
            suddenDeath: nil,
            nextTeam: nil,
            catchUpPending: false,
            winner: nil,
            historyCounter: 0
        )
    }

    /// Restores a saved deck order and draw position without shuffling again.
    public init(seed: UInt64, state: GameState, undoStack: [UndoMark]) {
        self.seed = seed
        self.state = state
        self.undoStack = undoStack
    }

    public init(
        orderedCards: [SpectrumCard],
        index: Int,
        rng: SeededRNG,
        seed: UInt64,
        firstTeam: TeamID = .amber,
        winTarget: Int = 10,
        spicyEnabled: Bool = false,
        names: [TeamID: String]? = nil
    ) {
        precondition(!orderedCards.isEmpty)
        self.seed = seed
        self.undoStack = []
        self.state = GameState(
            teamNames: names ?? [.amber: "Amber", .violet: "Violet"],
            scores: GameEngine.openingScores(first: firstTeam),
            activeTeam: firstTeam,
            firstTeam: firstTeam,
            winTarget: max(1, winTarget),
            phase: .setup,
            spicyEnabled: spicyEnabled,
            deck: DeckState(cards: orderedCards, index: min(max(0, index), orderedCards.count)),
            rng: rng,
            round: nil,
            history: [],
            suddenDeath: nil,
            nextTeam: nil,
            catchUpPending: false,
            winner: nil,
            historyCounter: 0
        )
    }

    public static func openingScores(first: TeamID) -> [TeamID: Int] {
        var scores: [TeamID: Int] = [.amber: 0, .violet: 0]
        scores[first.other] = 1
        return scores
    }

    public var canUndo: Bool { !undoStack.isEmpty }

    public func score(_ team: TeamID) -> Int { state.score(team) }

    public mutating func rename(_ team: TeamID, to raw: String) throws {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 24 else { throw GameError.invalidName }
        state.teamNames[team] = trimmed
    }

    public mutating func setTeamColor(_ team: TeamID, to color: TeamColor) throws {
        guard state.phase == .setup, undoStack.isEmpty else { throw GameError.wrongPhase(state.phase) }
        if state.color(team.other) == color {
            state.teamColors[team.other] = state.color(team)
        }
        state.teamColors[team] = color
    }

    public mutating func setWinTarget(_ value: Int) throws {
        guard state.phase == .setup, undoStack.isEmpty else { throw GameError.wrongPhase(state.phase) }
        guard value >= 1 else { throw GameError.invalidTarget }
        state.winTarget = value
    }

    public mutating func setFirstTeam(_ team: TeamID) throws {
        guard state.phase == .setup, undoStack.isEmpty, state.history.isEmpty else {
            throw GameError.wrongPhase(state.phase)
        }
        state.firstTeam = team
        state.activeTeam = team
        state.scores = GameEngine.openingScores(first: team)
    }

    /// Puts the card with this left word at the front of an unstarted deck.
    /// The scripted demo uses it so the photographed round is a stable pair.
    public mutating func moveToFront(left: String) {
        guard state.phase == .setup, state.round == nil, state.history.isEmpty else { return }
        guard let index = state.deck.cards.firstIndex(where: { $0.left == left }) else { return }
        if index != 0 {
            state.deck.cards.swapAt(0, index)
        }
        state.deck.index = 0
    }

    /// Starts a fresh match. The deck order and draw index stay put so a new
    /// match does not repeat cards the table already saw.
    public mutating func newMatch(firstTeam: TeamID, winTarget: Int, names: [TeamID: String]) {
        undoStack.removeAll()
        state.scores = GameEngine.openingScores(first: firstTeam)
        state.activeTeam = firstTeam
        state.firstTeam = firstTeam
        state.winTarget = max(1, winTarget)
        state.teamNames = names
        state.phase = .setup
        state.round = nil
        state.history = []
        state.suddenDeath = nil
        state.nextTeam = nil
        state.catchUpPending = false
        state.winner = nil
        state.historyCounter = 0
        state.skipsLeft = 2
    }

    public mutating func replaceDeck(cards: [SpectrumCard], spicy: Bool, reshuffle: Bool) {
        precondition(!cards.isEmpty)
        if reshuffle {
            var deck = DeckState(cards: cards, index: 0)
            deck.shuffle(using: &state.rng)
            state.deck = deck
        } else {
            state.deck = DeckState(cards: cards, index: 0)
        }
        state.spicyEnabled = spicy
        state.seenCardIDs = []
        state.skipsLeft = 2
    }

    public mutating func startGame() throws {
        guard state.phase == .setup else { throw GameError.wrongPhase(state.phase) }
        let second = state.firstTeam.other
        if state.score(second) >= state.winTarget || state.score(state.firstTeam) >= state.winTarget {
            let checkpoint = state
            let amber = state.score(.amber)
            let violet = state.score(.violet)
            if amber == violet {
                let opener = second
                state.suddenDeath = SuddenDeath(queue: [opener, opener.other], openedBy: opener)
                state.nextTeam = opener
                state.phase = .reveal
                state.winner = nil
            } else {
                state.winner = amber > violet ? .amber : .violet
                state.phase = .gameOver
            }
            pushUndo(UndoMark(state: checkpoint))
            return
        }
        try beginRound()
    }

    public mutating func showTarget() throws {
        guard state.phase == .lookAway else { throw GameError.wrongPhase(state.phase) }
        state.phase = .psychicPeek
    }

    public mutating func hideTarget() throws {
        guard state.phase == .psychicPeek else { throw GameError.wrongPhase(state.phase) }
        state.phase = .teamGuess
    }

    public static let skipsPerTurn = 2

    /// Skip is offered only while the topic is on screen for the clue giver.
    public static func skipTopicIsOffered(phase: Phase, skipsLeft: Int) -> Bool {
        phase == .psychicPeek && skipsLeft > 0
    }

    public var canSkipTopic: Bool {
        GameEngine.skipTopicIsOffered(phase: state.phase, skipsLeft: state.skipsLeft)
    }

    /// Replaces the current card before the clue is given. Two skips a turn.
    /// A skipped card is not dealt again in this match.
    public mutating func skipTopic() throws {
        guard GameEngine.skipTopicIsOffered(phase: state.phase, skipsLeft: state.skipsLeft) else {
            if state.phase != .psychicPeek { throw GameError.wrongPhase(state.phase) }
            throw GameError.noSkips
        }
        guard var round = state.round else { throw GameError.noRound }
        if !state.seenCardIDs.contains(round.card.id) {
            state.seenCardIDs.append(round.card.id)
        }
        var avoiding = Set(state.seenCardIDs)
        if avoiding.count >= Set(state.deck.cards.map(\.id)).count {
            avoiding = [round.card.id]
            state.seenCardIDs = [round.card.id]
        }
        let card = state.deck.drawUnseen(using: &state.rng, avoiding: avoiding)
        if !state.seenCardIDs.contains(card.id) {
            state.seenCardIDs.append(card.id)
        }
        let center = nextCenter()
        round.card = card
        round.layout = DialProportions.layout(center: center)
        round.needle = 0.5
        round.clue = ""
        round.call = nil
        round.points = nil
        state.round = round
        state.skipsLeft -= 1
        state.phase = .psychicPeek
    }

    public mutating func setClue(_ clue: String) throws {
        guard state.phase == .psychicPeek || state.phase == .teamGuess else {
            throw GameError.wrongPhase(state.phase)
        }
        guard var round = state.round else { throw GameError.noRound }
        let trimmed = clue.trimmingCharacters(in: .whitespacesAndNewlines)
        round.clue = String(trimmed.prefix(80))
        state.round = round
    }

    public mutating func setNeedle(_ value: Double) throws {
        guard state.phase == .teamGuess else { throw GameError.wrongPhase(state.phase) }
        guard var round = state.round else { throw GameError.noRound }
        round.needle = min(1, max(0, value))
        state.round = round
    }

    public mutating func lockIn() throws {
        guard state.phase == .teamGuess else { throw GameError.wrongPhase(state.phase) }
        guard state.round != nil else { throw GameError.noRound }
        pushUndo(UndoMark(state: state))
        state.phase = .opponentCall
    }

    public mutating func call(_ side: Side) throws {
        guard state.phase == .opponentCall else { throw GameError.wrongPhase(state.phase) }
        pushUndo(UndoMark(state: state))
        guard var round = state.round else { throw GameError.noRound }
        let active = state.activeTeam
        let other = active.other
        let result = Scoring.evaluate(needle: round.needle, layout: round.layout, call: side)
        round.call = side
        round.points = result
        state.scores[active] = state.score(active) + result.active
        state.scores[other] = state.score(other) + result.opponent

        let stillBehind = result.active == 4 && state.score(active) < state.score(other)
        let inSuddenDeath = state.suddenDeath != nil

        state.historyCounter += 1
        state.history.append(
            HistoryEntry(
                id: state.historyCounter,
                activeTeam: active,
                card: round.card,
                clue: round.clue,
                needle: round.needle,
                targetCenter: round.layout.center,
                activePoints: result.active,
                call: side,
                opponentPoints: result.opponent,
                catchUpTriggered: stillBehind && !inSuddenDeath,
                suddenDeath: inSuddenDeath,
                scoreAmber: state.score(.amber),
                scoreViolet: state.score(.violet)
            )
        )

        if var sudden = state.suddenDeath {
            if !stillBehind, !sudden.queue.isEmpty, sudden.queue[0] == active {
                sudden.queue.removeFirst()
            }
            if sudden.queue.isEmpty && !stillBehind {
                let amber = state.score(.amber)
                let violet = state.score(.violet)
                if amber == violet {
                    let opener = sudden.openedBy.other
                    state.suddenDeath = SuddenDeath(queue: [opener, opener.other], openedBy: opener)
                    state.nextTeam = opener
                    state.catchUpPending = false
                    state.winner = nil
                    state.phase = .reveal
                } else {
                    state.suddenDeath = sudden
                    state.winner = amber > violet ? .amber : .violet
                    state.nextTeam = nil
                    state.catchUpPending = false
                    state.phase = .gameOver
                }
            } else {
                state.suddenDeath = sudden
                state.catchUpPending = stillBehind
                state.nextTeam = stillBehind ? active : sudden.queue.first
                state.winner = nil
                state.phase = .reveal
            }
        } else {
            let amber = state.score(.amber)
            let violet = state.score(.violet)
            let target = state.winTarget
            if amber >= target || violet >= target {
                state.catchUpPending = false
                if amber == violet {
                    let opener = other
                    state.suddenDeath = SuddenDeath(queue: [opener, opener.other], openedBy: opener)
                    state.nextTeam = opener
                    state.winner = nil
                    state.phase = .reveal
                } else {
                    state.winner = amber > violet ? .amber : .violet
                    state.nextTeam = nil
                    state.phase = .gameOver
                }
            } else if stillBehind {
                state.catchUpPending = true
                state.nextTeam = active
                state.winner = nil
                state.phase = .reveal
            } else {
                state.catchUpPending = false
                state.nextTeam = other
                state.winner = nil
                state.phase = .reveal
            }
        }

        if let last = state.history.indices.last, state.phase != .gameOver {
            state.history[last].catchUpTriggered = state.catchUpPending && state.suddenDeath == nil
        }
        state.round = round
    }

    public mutating func continueAfterReveal() throws {
        guard state.phase == .reveal else { throw GameError.wrongPhase(state.phase) }
        guard state.winner == nil else { throw GameError.wrongPhase(.gameOver) }
        try beginRound()
    }

    public mutating func undo() throws {
        guard let mark = undoStack.popLast() else { throw GameError.nothingToUndo }
        state.phase = mark.phase
        state.scores = mark.scores
        state.activeTeam = mark.activeTeam
        state.round = mark.round
        state.history = mark.history
        state.historyCounter = mark.historyCounter
        state.suddenDeath = mark.suddenDeath
        state.nextTeam = mark.nextTeam
        state.catchUpPending = mark.catchUpPending
        state.winner = mark.winner
    }

    private mutating func nextCenter() -> Double {
        if let pinned = pinnedCenter {
            pinnedCenter = nil
            return DialProportions.randomCenter(unit: pinned)
        }
        return DialProportions.randomCenter(using: &state.rng)
    }

    private mutating func beginRound() throws {
        guard state.phase == .setup || state.phase == .reveal else {
            throw GameError.wrongPhase(state.phase)
        }
        guard state.winner == nil else { throw GameError.wrongPhase(.gameOver) }
        guard !state.deck.cards.isEmpty else { throw GameError.emptyDeck }
        let checkpoint = state
        if state.phase == .reveal, let next = state.nextTeam {
            state.activeTeam = next
        }
        let catchUp = checkpoint.catchUpPending
        let sudden = state.suddenDeath != nil
        let card = state.deck.drawUnseen(using: &state.rng, avoiding: Set(state.seenCardIDs))
        if !state.seenCardIDs.contains(card.id) {
            state.seenCardIDs.append(card.id)
        }
        state.skipsLeft = GameEngine.skipsPerTurn
        let center = nextCenter()
        let layout = DialProportions.layout(center: center)
        state.round = RoundSnapshot(
            card: card,
            layout: layout,
            needle: 0.5,
            clue: "",
            call: nil,
            points: nil,
            isCatchUp: catchUp,
            isSuddenDeath: sudden
        )
        state.catchUpPending = false
        state.nextTeam = nil
        state.phase = .lookAway
        pushUndo(UndoMark(state: checkpoint))
    }

    private mutating func pushUndo(_ mark: UndoMark) {
        undoStack.append(mark)
        if undoStack.count > GameEngine.undoCap {
            undoStack.removeFirst(undoStack.count - GameEngine.undoCap)
        }
    }
}
