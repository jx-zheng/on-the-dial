import Darwin
import OnTheDialCore
import SwiftUI

struct SetupView: View {
    @ObservedObject var model: GameModel
    @FocusState private var focusedTeam: TeamID?

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 6) {
                Text("On the Dial")
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
                Text("A pass-and-play spectrum game for one Mac. Two teams, one needle, no network.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            HStack(alignment: .top, spacing: 16) {
                teamEditor(.amber, name: $model.nameAmber)
                teamEditor(.violet, name: $model.nameViolet)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Who goes first")
                    .font(.system(.headline, design: .rounded))
                HStack {
                    firstButton(.amber)
                    firstButton(.violet)
                }
                Text(bonusLine)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Stepper(value: Binding(
                    get: { model.engine.state.winTarget },
                    set: { model.setWinTarget($0) }
                ), in: 4...21) {
                    Text("First to \(model.engine.state.winTarget)")
                        .accessibilityIdentifier("winTargetValue")
                }
                .accessibilityIdentifier("winTargetStepper")
                Spacer()
                Toggle("Spicy pack", isOn: Binding(
                    get: { model.engine.state.spicyEnabled },
                    set: { model.setSpicy($0) }
                ))
                .toggleStyle(.switch)
                .accessibilityIdentifier("spicyToggle")
                .accessibilityLabel("Spicy pack")
            }
            if let status = model.status {
                Text(status).foregroundStyle(.red)
            }
            Button("Start the match") { model.startGame() }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityIdentifier("startGame")
            Text("Pass the Mac to the clue giver when the match begins. Everyone else will be asked to look away.")
            #if DEBUG || DEMO
            .onChange(of: model.focusAmberField) { _, focused in
                focusedTeam = focused ? .amber : nil
            }
            #endif
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private var bonusLine: String {
        let second = model.engine.state.firstTeam.other
        let name = second == .amber ? model.nameAmber : model.nameViolet
        return "\(name) starts with 1 point for going second."
    }

    private func teamEditor(_ team: TeamID, name: Binding<String>) -> some View {
        let color = model.teamColor(team)
        let selected = model.engine.state.color(team)
        let taken = model.engine.state.color(team.other)
        return VStack(alignment: .leading, spacing: 8) {
            Text(team == .amber ? "Team one" : "Team two")
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField("Team name", text: name)
                .textFieldStyle(.plain)
                .font(.system(size: 22, weight: .semibold, design: .rounded))
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .center)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
                )
                .focused($focusedTeam, equals: team)
                .accessibilityIdentifier("teamName.\(team.rawValue)")
            HStack(spacing: 8) {
                ForEach(TeamColor.allCases, id: \.self) { swatch in
                    let isSelected = swatch == selected
                    let isOther = swatch == taken
                    Button {
                        model.setTeamColor(team, to: swatch)
                    } label: {
                        ZStack {
                            Circle()
                                .fill(Theme.color(swatch))
                                .frame(width: 20, height: 20)
                            if isSelected {
                                Circle()
                                    .strokeBorder(Color.white, lineWidth: 2)
                                    .frame(width: 18, height: 18)
                                Circle()
                                    .strokeBorder(Theme.color(swatch), lineWidth: 1.5)
                                    .frame(width: 24, height: 24)
                            } else if isOther {
                                Circle()
                                    .fill(Color.primary.opacity(0.35))
                                    .frame(width: 5, height: 5)
                            }
                        }
                        .frame(width: 24, height: 24)
                        .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help(swatch.displayName)
                    .accessibilityLabel("\(team == .amber ? "Team one" : "Team two") \(swatch.displayName) color")
                    .accessibilityIdentifier("teamColor.\(team.rawValue).\(swatch.rawValue)")
                }
            }
            Text("\(model.engine.score(team))")
                .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(color)
                .accessibilityIdentifier("score.\(team.rawValue)")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(model.engine.state.firstTeam == team ? color : Color.clear, lineWidth: 3)
        )
    }

    private func firstButton(_ team: TeamID) -> some View {
        let title = team == .amber ? model.nameAmber : model.nameViolet
        return Button(title.isEmpty ? "Team" : title) {
            model.chooseFirst(team)
        }
        .buttonStyle(.bordered)
        .tint(model.engine.state.firstTeam == team ? model.teamColor(team) : nil)
        .accessibilityIdentifier("firstTeam.\(team.rawValue)")
    }
}

struct PlayView: View {
    @ObservedObject var model: GameModel
    @ObservedObject var dial: DialModel
    @State private var missShake: CGFloat = 0

    private var state: GameState { model.engine.state }
    private var round: RoundSnapshot? { state.round }

    var body: some View {
        VStack(spacing: 14) {
            scoreboard
            if state.phase == .lookAway {
                lookAway
            } else {
                spectrum
                dialStack
                if let clue = round?.clue, !clue.isEmpty, state.phase != .psychicPeek {
                    Text("“\(clue)”")
                        .font(.system(.title3, design: .rounded))
                }
                controls
            }
            if let status = model.status {
                Text(status).font(.caption).foregroundStyle(.red)
            }
        }
        .onChange(of: model.revealSerial) { _, serial in
            guard serial > 0, !model.reduceMotion else { return }
            if (state.phase == .reveal || state.phase == .gameOver),
               let points = round?.points, points.active == 0 {
                withAnimation(.linear(duration: 0.44)) {
                    missShake += 1
                }
            }
        }
    }

    private var scoreboard: some View {
        HStack(alignment: .center, spacing: 12) {
            teamPill(.amber)
            VStack(spacing: 4) {
                Text(turnLine)
                    .font(.system(.headline, design: .rounded))
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("turnBanner")
                Text("Round \(roundNumber)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: 280)
            teamPill(.violet)
        }
    }

    private func teamPill(_ team: TeamID) -> some View {
        let active = state.activeTeam == team && state.phase != .gameOver
        let tint = model.teamColor(team)
        let score = state.score(team)
        return VStack(alignment: .leading, spacing: 4) {
            Text(state.name(team))
                .font(.system(.title3, design: .rounded).weight(.semibold))
                .accessibilityIdentifier("name.\(team.rawValue)")
            Text("\(score)")
                .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(tint)
                .contentTransition(.numericText())
                .animation(model.reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.68), value: score)
                .accessibilityIdentifier("score.\(team.rawValue)")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(active ? tint : Color.clear, lineWidth: 3)
        )
        .shadow(color: active ? tint.opacity(0.20) : .clear, radius: 10, y: 2)
    }

    private var roundNumber: Int {
        switch state.phase {
        case .reveal, .gameOver:
            return max(state.history.count, 1)
        default:
            return state.history.count + (round == nil ? 0 : 1)
        }
    }

    private var turnLine: String {
        let name = state.name(state.activeTeam)
        switch state.phase {
        case .lookAway, .psychicPeek:
            return "\(name) gives the clue"
        case .teamGuess:
            return "\(name) places the needle"
        case .opponentCall:
            return "\(state.name(state.activeTeam.other)) calls the side"
        case .reveal:
            if state.winner != nil { return "Match over" }
            if state.catchUpPending { return "\(name) goes again" }
            if state.suddenDeath != nil { return "Sudden death" }
            return "Points are in"
        case .gameOver:
            return "Match over"
        case .setup:
            return ""
        }
    }

    private var lookAway: some View {
        VStack(spacing: 18) {
            Image(systemName: "eye.slash")
                .font(.system(size: 64, weight: .light))
                .foregroundStyle(.secondary)
            Text("Everyone else, look away")
                .font(.system(size: 36, weight: .semibold, design: .rounded))
                .multilineTextAlignment(.center)
            Text("Pass the Mac to the clue giver on \(state.name(state.activeTeam)). When only they can see the screen, show the target.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 560)
            Button("Show the target") { model.showTarget() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityIdentifier("showTarget")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var spectrum: some View {
        HStack {
            Text(round?.card.left ?? "")
                .frame(maxWidth: .infinity, alignment: .leading)
            if DialCover.showsAxisArrow(in: state.phase) {
                Image(systemName: "arrow.left.and.right")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            Text(round?.card.right ?? "")
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.system(size: 26, weight: .semibold, design: .rounded))
    }

    private var dialStack: some View {
        DialView(
            dial: dial,
            layout: round?.layout,
            showsTarget: showsTarget,
            showsNeedle: DialCover.showsNeedle(in: state.phase),
            enabled: state.phase == .teamGuess,
            revealCenter: state.phase == .psychicPeek ? round?.layout.center : nil,
            debugReadout: false,
            teamColor: model.teamColor(state.activeTeam)
        )
        .overlay(
            RevealBurstView(
                serial: (state.phase == .reveal || state.phase == .gameOver) ? model.revealSerial : 0,
                points: round?.points?.active ?? 0,
                needlePosition: round?.needle ?? dial.position,
                teamColor: model.teamColor(state.activeTeam),
                reduceMotion: model.reduceMotion
            )
        )
        .modifier(ShakeEffect(amount: 9, shakesPerUnit: 3, animatableData: missShake))
        .frame(maxWidth: 760, maxHeight: 430)
    }

    private var showsTarget: Bool {
        switch state.phase {
        case .psychicPeek, .reveal, .gameOver: return true
        default: return false
        }
    }

    @ViewBuilder
    private var controls: some View {
        switch state.phase {
        case .psychicPeek:
            VStack(spacing: 10) {
                Text("Only the clue giver looks")
                    .font(.system(.title2, design: .rounded).weight(.semibold))
                Text("Memorize where the 4 sits, say one clue, then hide the target.")
                    .foregroundStyle(.secondary)
                TextField("Optional clue for the history", text: Binding(
                    get: { round?.clue ?? "" },
                    set: { model.setClue($0) }
                ))
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 420)
                .accessibilityIdentifier("clueField")
                if model.canSkipTopic {
                    skipButton
                }
                Button("Hide and hand it back") { model.hideTarget() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier("hideTarget")
                    .accessibilityValue(String(format: "%.4f", round?.layout.center ?? -1))
            }
        case .teamGuess:
            VStack(spacing: 10) {
                Text("Where does the clue land?")
                    .font(.system(.title2, design: .rounded).weight(.semibold))
                Text("Drag or swipe the needle. Arrows nudge it. Shift-arrows move faster.")
                    .foregroundStyle(.secondary)
                #if DEBUG || DEMO
                if Runtime.config.uitest {
                    HStack(spacing: 8) {
                        Button("-10") { model.nudge(-10) }.accessibilityIdentifier("nudgeLeft")
                        Button("+10") { model.nudge(10) }.accessibilityIdentifier("nudgeRight")
                        Button("-1") { model.nudge(-1) }.accessibilityIdentifier("stepLeft")
                        Button("+1") { model.nudge(1) }.accessibilityIdentifier("stepRight")
                    }
                    .controlSize(.small)
                    .font(.system(size: 11, design: .monospaced))
                }
                #endif
                Button("Lock in") { model.lockIn() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier("lockIn")
                    .accessibilityValue(String(format: "%.4f", dial.position))
            }
        case .opponentCall:
            VStack(spacing: 10) {
                Text(SideCallCopy.headline)
                    .font(.system(.title2, design: .rounded).weight(.semibold))
                Text(SideCallCopy.subline(
                    team: state.name(state.activeTeam.other),
                    leftWord: round?.card.left ?? "the left"
                ))
                    .foregroundStyle(.secondary)
                HStack(spacing: 16) {
                    Button(SideCallCopy.leftButton) { model.call(.left) }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                        .accessibilityIdentifier("callLeft")
                        .accessibilityLabel(SideCallCopy.leftButton)
                        .accessibilityHint(SideCallCopy.leftHint)
                    Button(SideCallCopy.rightButton) { model.call(.right) }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                        .accessibilityIdentifier("callRight")
                        .accessibilityLabel(SideCallCopy.rightButton)
                        .accessibilityHint(SideCallCopy.rightHint)
                }
            }
        case .reveal, .gameOver:
            revealControls
        default:
            EmptyView()
        }
    }

    private var revealControls: some View {
        VStack(spacing: 8) {
            Text(state.phase == .gameOver ? "The reveal" : "The reveal")
                .font(.system(.title2, design: .rounded).weight(.semibold))
            if let points = round?.points {
                Text("\(state.name(state.activeTeam)) scores \(points.active).")
                    .font(.system(.title3, design: .rounded))
                Text(sideLine(points))
                    .foregroundStyle(.secondary)
            }
            if state.catchUpPending {
                Text("\(state.name(state.activeTeam)) hit 4 and is still behind, so they go again.")
                    .accessibilityIdentifier("catchUpBanner")
            }
            if state.suddenDeath != nil, state.winner == nil {
                Text("Tied on the target. Each team takes one more turn.")
                    .accessibilityIdentifier("suddenDeathBanner")
            }
            if state.winner == nil {
                Button(continueTitle) { model.continueRound() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier("continueRound")
            }
        }
    }

    private var skipButton: some View {
        Button(model.skipTitle) { model.skipTopic() }
            .disabled(!model.canSkipTopic)
            .accessibilityIdentifier("skipTopic")
            .accessibilityLabel("Skip topic, \(model.engine.state.skipsLeft) left")
    }

    private var continueTitle: String {
        if state.catchUpPending { return "Same team again" }
        if state.suddenDeath != nil { return "Continue sudden death" }
        return "Next team"
    }

    private func sideLine(_ points: RoundPoints) -> String {
        let other = state.name(state.activeTeam.other)
        if points.active == 4 { return "Bullseye. \(other) does not score a side point." }
        if points.opponent == 1 { return "\(other) called the side and scores 1." }
        return "\(other) missed the side call."
    }
}

struct WinOverlay: View {
    var name: String
    var color: Color
    var reduceMotion: Bool = false
    @State private var appeared = false

    var body: some View {
        ZStack {
            FireworksCanvas(teamColor: color, reduceMotion: reduceMotion)
                .ignoresSafeArea()
            VStack(spacing: 8) {
                Text("That's the game")
                    .font(.system(.title3, design: .rounded))
                    .foregroundStyle(.secondary)
                Text("\(name) wins")
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
                    .accessibilityIdentifier("winBanner")
            }
            .padding(32)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(color, lineWidth: 3)
            )
            .scaleEffect(appeared || reduceMotion ? 1.0 : 0.92)
            .animation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.72), value: appeared)
            .padding(.bottom, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { appeared = true }
    }
}

struct FooterBar: View {
    @ObservedObject var model: GameModel

    #if DEBUG || DEMO
    private var shotPrefix: String { Runtime.config.appearance == "dark" ? "dark" : "light" }

    private let shotNames = [
        "setup", "setup-focused", "look-away", "psychic-reveal", "team-guessing", "opponent-call",
        "reveal-score", "history", "how-to", "catch-up", "win"
    ]
    #endif

    var body: some View {
        HStack(spacing: 12) {
            #if DEBUG || DEMO
            if Runtime.config.uitest {
                ForEach(shotNames, id: \.self) { name in
                    Button(name) { WindowShot.save("\(self.shotPrefix)-\(name)") }
                        .accessibilityIdentifier("capture-\(name)")
                        .opacity(0.02)
                        .frame(width: 8, height: 8)
                }
            }
            #endif
            Button("How to Play") { model.showHowTo = true }
                .accessibilityIdentifier("howToButton")
            Button("History") { model.showHistory = true }
                .accessibilityIdentifier("historyButton")
            Button("Undo") { model.undo() }
                .disabled(!model.canUndo)
                .accessibilityIdentifier("undoButton")
            Button(model.muted ? "Unmute" : "Mute") { model.toggleMute() }
                .accessibilityIdentifier("muteButton")
                .accessibilityValue("\(model.engine.state.score(.amber)) \(model.engine.state.score(.violet))")
            Spacer()
            Button("New Game") { model.newGame() }
                .accessibilityIdentifier("newGameButton")
        }
        .buttonStyle(.bordered)
    }
}
