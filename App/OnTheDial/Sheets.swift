import OnTheDialCore
import SwiftUI

struct HowToView: View {
    var close: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("How to play")
                        .font(.system(size: 32, weight: .semibold, design: .rounded))
                        .accessibilityIdentifier("howToSheet")
                    Spacer()
                    Button("Close", action: close)
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("closeSheet")
                }
                Text("Two teams, one Mac. Pass it around. The clue is spoken out loud. The app keeps score, hides the target, and remembers the deck.")
                rule("The dial", "A semicircle runs from the left idea to the right idea. Somewhere on it sits a fan of five bands: 2, then 3, then 4 in the middle, then 3, then 2. The fan is placed at random and always fits on the dial. The 4 is the narrowest band.")
                rule("Giving the clue", "Everyone else looks away. The clue giver peeks, picks one everyday thing that would sit on that spot, says it, and hides the target before handing the Mac back. Skip synonyms of the card. Skip numbers. A short clue is easier to place.")
                rule("Skip topic", "The skip control is on screen only while the topic is showing. Two skips each turn. A skipped card does not come back in this match.")
                rule("The guess", "The active team drags the needle or swipes up and down with two fingers. Let go and it coasts, then settles. Arrow keys nudge one degree; hold Shift for a bigger nudge. Lock the needle when the team agrees.")
                rule("Left or right", "The other team says whether the target is left or right of the needle. Left means toward the left idea.")
                rule("Points", "The active team scores the band under the needle, or zero if it missed. A needle sitting on the line between two bands scores the higher one. The other team scores 1 for a correct side call, except when the active team hit the 4. A bullseye blocks that point.")
                rule("Catch-up", "Score a 4 and, after the points are added, still have strictly fewer points than the other team? You play again right away, with a new card and a new target.")
                rule("Winning", "The first team starts at 0. The team that goes second starts at 1, so the opening turn is not a free advantage. The match is usually first to 10, and you can change that before the first clue. When a turn ends with someone at the target, the higher score wins. That includes a side point that pushes the other team over the line. If both teams are on the same number at or above the target, it is sudden death: each team takes one more turn, side points included, and the higher total wins. Still tied? Do it again. The team that did not open the last pair of sudden-death turns opens the next one. A 4 that leaves a team behind still earns another immediate turn, including during sudden death.")
                rule("Undo", "Undo steps back one moment: from the score to the side call, then to the guess, with the needle put back and the target still hidden. Leaving the round spends that card, so the next one is new. Undo again to walk further back, including after a win.")
                rule("Shortcuts", "New game ⌘N. Show or hide the target ⌘R. Lock in ⌘Return. Skip topic ⌘⇧S. During the guess, arrows nudge the needle. During the side call, Left, Right, L, and R choose a side. Undo ⌘Z. Mute ⌘M. How to play ⌘?. Full screen ⌃⌘F.")
                rule("Spicy pack", "Off by default. Turn it on before the match for edgier, grown-up humor. It stays non-explicit: no slurs and nothing sexual. Turning it on reshuffles the deck.")
            }
            .padding(28)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Backdrop())
    }

    private func rule(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 18, weight: .semibold, design: .rounded))
            Text(body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct HistoryView: View {
    var entries: [HistoryEntry]
    var names: [TeamID: String]
    var close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Round history")
                    .font(.system(size: 32, weight: .semibold, design: .rounded))
                    .accessibilityIdentifier("historySheet")
                Spacer()
                Button("Close", action: close)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("closeSheet")
            }
            if entries.isEmpty {
                Text("No rounds yet. The scoreboard will remember each clue, needle, and score.")
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(entries.reversed()) { entry in
                            HistoryRow(entry: entry, names: names)
                        }
                    }
                }
            }
        }
        .padding(28)
        .frame(minWidth: 560, minHeight: 420)
        .background(Backdrop())
    }
}

private struct HistoryRow: View {
    var entry: HistoryEntry
    var names: [TeamID: String]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(names[entry.activeTeam] ?? "Team") · \(entry.card.left)  ↔  \(entry.card.right)")
                .font(.system(.headline, design: .rounded))
            Text(detail)
                .font(.system(.callout))
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var detail: String {
        let clue = entry.clue.isEmpty ? "Spoken clue" : "“\(entry.clue)”"
        let side = entry.call == .left ? "left" : "right"
        let extra = entry.catchUpTriggered ? " Catch-up turn earned." : ""
        let sudden = entry.suddenDeath ? " Sudden death." : ""
        return "\(clue). Needle at \(String(format: "%.2f", entry.needle)). Scored \(entry.activePoints). Side call \(side) for \(entry.opponentPoints).\(extra)\(sudden) Score \(entry.scoreAmber)–\(entry.scoreViolet)."
    }
}
