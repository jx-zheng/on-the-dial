# On the Dial

A local pass-and-play spectrum game for one Mac. Two teams share the laptop.

There is no network. Accounts are not part of the app. Nothing is sent off the machine.

The app targets macOS 14 and later on Apple Silicon. The rules engine is a plain Swift package, `OnTheDialCore`, and its tests run on Linux as well as on a Mac.

## Play

1. Name the teams and choose who goes first. The team that goes second starts with 1 point.
2. Everyone but the clue giver looks away. The clue giver peeks at the hidden fan, says one clue, and hides the target.
3. The active team drags the needle. Let go and it coasts, then settles on a degree mark. Arrow keys nudge one degree; Shift-arrow jumps ten.
4. The other team calls whether the center of the target is left or right of the needle.
5. The shutter opens. The active team scores 4, 3, 2, or 0. A needle on the line between two bands scores the higher one. The other team scores 1 for a correct side call, unless the active team hit the 4.
6. A 4 that still leaves that team strictly behind earns another turn immediately.
7. First to the target (10 unless you change it) wins. If both teams land on the same score at or above the target, each team takes one sudden-death turn, side points included. The higher total wins. A remaining tie starts another pair of turns, and the team that did not open the previous pair opens the next one.
8. Undo (⌘Z) steps back one moment. From the score it returns to the side call, then to the guess, with the needle restored and the target still hidden. Leaving the round spends that card.

The five-band fan sits inside the dial. Cards are original.

The Spicy pack is optional. It is edgier adult humor, and it stays non-explicit.

## Cards

| Pack | Count |
| --- | ---: |
| Family | 2644 |
| Spicy | 263 |

Regenerate the bundled JSON with `python3 scripts/generate_cards.py`. Sounds are synthesized by `python3 scripts/generate_sounds.py`. The icon is drawn by `python3 scripts/generate_icon.py`. Nothing is downloaded.

The deck is shuffled once and then dealt without repeats. Order and position are stored in Application Support so the next launch continues the same deck. When the deck is spent it is shuffled again. Mute is stored in preferences.

## Build on a Mac

```bash
scripts/build-release.sh dist
open dist/OnTheDial.app
```

The script generates the Xcode project with XcodeGen, builds Release, and ad-hoc signs the app. If the machine has exactly one Apple Development identity, the script re-signs with that identity's hash. No team id is written into the project.

```bash
dist/OnTheDial.app/Contents/MacOS/OnTheDial --selftest
dist/OnTheDial.app/Contents/MacOS/OnTheDial --snapshot /tmp/onthedial-snapshots
swift test
```

`--selftest` plays a scripted match through the rules engine and exits 0 or 1. `--snapshot` writes light and dark PNGs at 2x with ImageRenderer. The automated Mac run records real window screenshots and a gameplay video instead.

Core tests on Linux:

```bash
swift test
```

## Shortcuts

| Action | Shortcut |
| --- | --- |
| New game | ⌘N |
| Show or hide the target | ⌘R |
| Lock in | ⌘Return |
| Nudge the needle | Left / Right arrow, Shift for a larger step |
| Call left or right | Left / Right arrow, or L / R, during the side call |
| Undo | ⌘Z |
| Mute | ⌘M |
| How to play | ⌘? |
| Full screen | ⌃⌘F |

## Performance

The needle's display link is created on release and invalidated when the needle settles. Nothing on screen uses a repeating timer or a timeline that stays active at rest. Sounds are short wav files, preloaded once. A normal match should stay well under 80 MB of resident memory, and an idle setup screen should sit near 0% CPU.

## Layout

- `Sources/OnTheDialCore` — rules, scoring, deck, cards
- `Tests/OnTheDialCoreTests` — rule and card tests
- `App` — SwiftUI app
- `UITests` — scripted match driven through the real window
- `scripts/build-release.sh` — Release `.app`
- `project.yml` — XcodeGen spec, bundle id `io.github.jx-zheng.onthedial`
