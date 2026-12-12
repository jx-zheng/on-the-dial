import AppKit
import Combine
import Foundation
import OnTheDialCore
import SwiftUI

enum SetupStep: Int, Equatable {
    case welcome
    case teams
    case rules
}

@MainActor
final class GameModel: ObservableObject {
    @Published var engine: GameEngine
    @Published var nameAmber: String
    @Published var nameViolet: String
    @Published var setupStep: SetupStep = .welcome
    @Published var showHowTo = false
    @Published var showHistory = false
    @Published var status: String?
    #if DEBUG || DEMO
    @Published var focusAmberField = false
    #endif
    @Published var muted: Bool
    @Published private(set) var revealSerial = 0

    let dial = DialModel()
    let sound = SoundPlayer()
    let reduceMotion: Bool
    private let persist: Bool
    private let keys = KeyBag()
    private var keyMonitor = false

    init(engine: GameEngine, mute: Bool = false, persist: Bool = false, reduceMotion: Bool = false) {
        LaunchTrace.write("model")
        self.engine = engine
        self.nameAmber = engine.state.name(.amber)
        self.nameViolet = engine.state.name(.violet)
        self.muted = mute
        self.persist = persist
        self.reduceMotion = reduceMotion
        dial.reduceMotion = reduceMotion
        dial.onTick = { [weak self] in self?.sound.playTick() }
        sound.muted = mute
    }

    func startInteraction() {
        guard !keyMonitor else { return }
        #if DEBUG || DEMO
        if !Runtime.config.uitest {
            sound.preload()
        }
        #else
        sound.preload()
        #endif
        installKeys()
    }

    static func makeFromLaunch() -> GameModel {
        let config = Runtime.config
        let family = (try? BundledCards.family()) ?? []
        let spicy = (try? BundledCards.spicy()) ?? []
        let pool = family.isEmpty
            ? [SpectrumCard(id: "fallback", left: "Quiet", right: "Loud")]
            : family
        #if DEBUG || DEMO
        if config.demo {
            let seed = config.seed ?? 424242
            let target = config.winTarget ?? 10
            let engine = GameEngine(cards: pool, seed: seed, winTarget: target, spicyEnabled: false)
            return GameModel(engine: engine, mute: true, persist: false, reduceMotion: false)
        }
        let mute = config.uitest ? false : UserDefaults.standard.bool(forKey: "onthedial.mute")
        let skipSaved = config.uitest
        #else
        let mute = UserDefaults.standard.bool(forKey: "onthedial.mute")
        let skipSaved = false
        #endif
        if !skipSaved, config.seed == nil, let saved = SessionStore.load() {
            let expected = Set((saved.state.spicyEnabled ? pool + spicy : pool).map(\.id))
            let actual = Set(saved.state.deck.cards.map(\.id))
            if expected == actual, !saved.state.deck.cards.isEmpty {
                let engine = GameEngine(seed: saved.seed, state: saved.state, undoStack: saved.undoStack)
                return GameModel(engine: engine, mute: saved.mute || mute, persist: true, reduceMotion: config.reduceMotion)
            }
        }
        var generator = SystemRandomNumberGenerator()
        let seed = config.seed ?? generator.next()
        let target = config.winTarget ?? 10
        let engine = GameEngine(cards: pool, seed: seed, winTarget: target, spicyEnabled: false)
        #if DEBUG || DEMO
        let persist = !config.uitest
        #else
        let persist = true
        #endif
        return GameModel(engine: engine, mute: mute, persist: persist, reduceMotion: config.reduceMotion)
    }

    var phase: Phase { engine.state.phase }
    var canUndo: Bool { engine.canUndo }

    func mutate(_ body: (inout GameEngine) throws -> Void) {
        var copy = engine
        do {
            try body(&copy)
            engine = copy
            status = nil
        } catch {
            status = "That move is not available right now."
        }
    }

    func setSpicy(_ enabled: Bool) {
        guard phase == .setup, !canUndo else { return }
        let cards = (try? BundledCards.pool(includeSpicy: enabled)) ?? engine.state.deck.cards
        guard !cards.isEmpty else { return }
        mutate { $0.replaceDeck(cards: cards, spicy: enabled, reshuffle: true) }
        save()
    }

    func chooseFirst(_ team: TeamID) {
        mutate { try $0.setFirstTeam(team) }
        save()
    }

    func teamColor(_ team: TeamID) -> Color {
        Theme.color(engine.state.color(team))
    }

    var activeGlowColor: Color {
        if let winner = engine.state.winner {
            return teamColor(winner)
        }
        if phase == .setup {
            return teamColor(engine.state.firstTeam)
        }
        return teamColor(engine.state.activeTeam)
    }

    func setTeamColor(_ team: TeamID, to swatch: TeamColor) {
        mutate { try $0.setTeamColor(team, to: swatch) }
        save()
    }

    func setWinTarget(_ value: Int) {
        mutate { try $0.setWinTarget(value) }
        save()
    }

    func playMenuTick() {
        sound.play("tick")
    }

    func startGame() {
        mutate {
            try $0.rename(.amber, to: nameAmber)
            try $0.rename(.violet, to: nameViolet)
            try $0.startGame()
        }
        if phase == .setup {
            status = "Give both teams a name before you start."
        } else {
            sound.play("chime")
        }
        save()
    }

    var canSkipTopic: Bool { engine.canSkipTopic }

    var skipTitle: String { "Skip topic (\(engine.state.skipsLeft) left)" }

    func skipTopic() {
        mutate { try $0.skipTopic() }
        guard status == nil else { return }
        dial.setImmediate(0.5)
        sound.play("whoosh")
        save()
    }

    func showTarget() {
        mutate { try $0.showTarget() }
        sound.play("chime")
        save()
    }

    func hideTarget() {
        mutate { try $0.hideTarget() }
        dial.setImmediate(engine.state.round?.needle ?? 0.5)
        sound.play("whoosh")
        save()
    }

    func setClue(_ text: String) {
        mutate { try $0.setClue(text) }
    }

    func lockIn() {
        dial.stop()
        mutate {
            try $0.setNeedle(dial.position)
            try $0.lockIn()
        }
        sound.playTick()
        save()
    }

    func call(_ side: Side) {
        guard phase == .opponentCall else { return }
        mutate { try $0.call(side) }
        guard status == nil else { return }
        let points = engine.state.round?.points
        revealSerial += 1
        sound.playReveal(
            activePoints: points?.active ?? 0,
            opponentPoints: points?.opponent ?? 0,
            win: engine.state.winner != nil
        )
        save()
    }

    func continueRound() {
        guard phase == .reveal, engine.state.winner == nil else { return }
        mutate { try $0.continueAfterReveal() }
        save()
    }

    func undo() {
        sound.cancelPending()
        dial.stop()
        mutate { try $0.undo() }
        nameAmber = engine.state.name(.amber)
        nameViolet = engine.state.name(.violet)
        if let needle = engine.state.round?.needle {
            dial.setImmediate(needle)
        }
        save()
    }

    func newGame() {
        sound.cancelPending()
        dial.stop()
        let names = engine.state.teamNames
        let first = engine.state.firstTeam
        let target = engine.state.winTarget
        mutate { $0.newMatch(firstTeam: first, winTarget: target, names: names) }
        nameAmber = engine.state.name(.amber)
        nameViolet = engine.state.name(.violet)
        setupStep = .teams
        save()
    }

    func toggleMute() {
        muted.toggle()
        sound.muted = muted
        if persist {
            UserDefaults.standard.set(muted, forKey: "onthedial.mute")
        }
        save()
    }

    func toggleCover() {
        switch phase {
        case .lookAway: showTarget()
        case .psychicPeek: hideTarget()
        default: break
        }
    }

    func performPrimary() {
        switch phase {
        case .lookAway: showTarget()
        case .psychicPeek: hideTarget()
        case .teamGuess: lockIn()
        case .reveal: continueRound()
        default: break
        }
    }

    func nudge(_ steps: Int) {
        guard phase == .teamGuess else { return }
        dial.nudge(steps: steps)
    }

    func save() {
        guard persist else { return }
        let session = SavedSession(seed: engine.seed, state: engine.state, undoStack: engine.undoStack, mute: muted)
        saveTicket &+= 1
        let ticket = saveTicket
        Self.latestSave = ticket
        DispatchQueue.global(qos: .utility).async {
            Thread.sleep(forTimeInterval: 0.25)
            guard ticket == Self.latestSave else { return }
            SessionStore.save(session)
        }
    }

    private var saveTicket = 0
    private static var latestSave = 0

    private func installKeys() {
        guard !keyMonitor else { return }
        keyMonitor = true
        keys.monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self else { return event }
                return self.handle(event) ? nil : event
            }
        }
        keys.scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self else { return event }
                return self.handleScroll(event) ? nil : event
            }
        }
    }

    private func handleScroll(_ event: NSEvent) -> Bool {
        guard phase == .teamGuess else { return false }
        if let window = event.window, window.sheetParent != nil || window.attachedSheet != nil {
            return false
        }
        if isTyping { return false }
        if event.phase == .mayBegin { return false }
        if event.phase == .ended || event.phase == .cancelled {
            if event.momentumPhase.isEmpty {
                dial.finishScroll()
            }
            return true
        }
        if event.momentumPhase == .ended || event.momentumPhase == .cancelled {
            dial.finishScroll()
            return true
        }
        if event.hasPreciseScrollingDeltas,
           abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) * 1.4,
           abs(event.scrollingDeltaY) < 0.25 {
            return false
        }
        let isMomentum = !event.momentumPhase.isEmpty
        let delta = DialSwipe.delta(
            scrollingDeltaY: Double(event.scrollingDeltaY),
            inverted: event.isDirectionInvertedFromDevice,
            precise: event.hasPreciseScrollingDeltas,
            isMomentum: isMomentum
        )
        if delta != 0 {
            dial.scrollBy(delta)
        }
        return true
    }

    private func handle(_ event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command) { return false }
        if isTyping { return false }
        let shift = event.modifierFlags.contains(.shift)
        let chars = event.charactersIgnoringModifiers?.lowercased() ?? ""
        switch event.keyCode {
        case 123:
            if phase == .teamGuess { nudge(shift ? -10 : -1); return true }
            if phase == .opponentCall { call(.left); return true }
        case 124:
            if phase == .teamGuess { nudge(shift ? 10 : 1); return true }
            if phase == .opponentCall { call(.right); return true }
        case 36, 76:
            performPrimary()
            return true
        case 49:
            performPrimary()
            return true
        default:
            if phase == .opponentCall, chars == "l" { call(.left); return true }
            if phase == .opponentCall, chars == "r" { call(.right); return true }
        }
        return false
    }

    private var isTyping: Bool {
        guard let responder = NSApp.keyWindow?.firstResponder else { return false }
        return responder is NSTextView
    }
}

final class KeyBag {
    var monitor: Any?
    var scrollMonitor: Any?
    deinit {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        if let scrollMonitor {
            NSEvent.removeMonitor(scrollMonitor)
        }
    }
}

private struct GameModelKey: FocusedValueKey {
    typealias Value = GameModel
}

extension FocusedValues {
    var gameModel: GameModel? {
        get { self[GameModelKey.self] }
        set { self[GameModelKey.self] = newValue }
    }
}
