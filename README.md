<p align="center">
  <img src="App/Assets.xcassets/AppIcon.appiconset/icon_256x256.png" width="128" alt="On the Dial">
</p>

<h1 align="center">On the Dial</h1>

<p align="center">Two teams share one Mac and place a clue on a hidden target.</p>

<p align="center">
  <img src="docs/screenshots/hero.png" width="720" alt="The guess, with the needle mid-dial">
</p>

## How to play

1. Everyone but the clue giver looks away. The clue giver peeks, says one everyday clue, and hides the target. Skip topic is on this screen only.

<p align="center">
  <img src="docs/screenshots/clue-light.png" width="360" alt="Clue, light">
  <img src="docs/screenshots/clue-dark.png" width="360" alt="Clue, dark">
</p>

2. The active team drags the needle. Let go and it coasts, then settles. Arrow keys nudge it.

<p align="center">
  <img src="docs/screenshots/guess-light.png" width="360" alt="Guess, light">
  <img src="docs/screenshots/guess-dark.png" width="360" alt="Guess, dark">
</p>

3. The other team says whether the target is left or right of the needle. Left means toward the left word.

<p align="center">
  <img src="docs/screenshots/call-light.png" width="360" alt="Side call, light">
  <img src="docs/screenshots/call-dark.png" width="360" alt="Side call, dark">
</p>

4. The target opens. The active team scores the band under the needle. The other team scores 1 for a correct side call, unless the guess hit the 4.

<p align="center">
  <img src="docs/screenshots/reveal-light.png" width="360" alt="Reveal, light">
  <img src="docs/screenshots/reveal-dark.png" width="360" alt="Reveal, dark">
</p>

The 4 band can sit on the rim. The outer bands are clipped at the edge of the dial.

<p align="center">
  <img src="docs/screenshots/edge-light.png" width="360" alt="A bullseye on the left rim, light">
  <img src="docs/screenshots/edge-dark.png" width="360" alt="A bullseye on the left rim, dark">
</p>

## Features

- Pass-and-play for two named teams on one Mac.
- 264 family pairs. The spicy pack adds 122 and stays off until you turn it on before the match.
- The clue giver can skip a topic only while it is showing. Two skips each turn. A skipped card does not come back in this match.
- The needle coasts after you let go, then settles on a degree.
- A needle on the line between two bands scores the higher band. A miss scores 0.
- Score a 4 and still trail, and you play again at once.
- The second team starts at 1. First to the target wins. That target is 10 unless you change it before the first clue. A tie at the target is sudden death.
- Undo steps back one moment, including from the score to the side call and from the side call to the guess.
- Mute, a history of the rounds, and a how-to-play sheet.
- Light and dark follow the Mac appearance.
- The match is stored on this Mac and continues the next time you open the app.

## Requirements

macOS 14.0 or later.

## Install

From a fresh clone, on a Mac with Xcode and XcodeGen:

```bash
brew install xcodegen
scripts/build-release.sh dist
open dist/OnTheDial.app
```

`scripts/build-release.sh` generates the Xcode project, builds Release, and ad-hoc signs the app. If the Mac has exactly one Apple Development identity, the script re-signs with that identity.

Check the rules engine, then the app:

```bash
swift test
dist/OnTheDial.app/Contents/MacOS/OnTheDial --selftest
```

`swift test` is what Linux CI runs. The Mac CI job runs `scripts/build-release.sh` and the self-test.

## Controls

| Action | Keys |
| --- | --- |
| New game | ⌘N |
| Undo | ⌘Z |
| Show or hide the target | ⌘R |
| Skip topic | ⌘⇧S |
| Lock in | ⌘Return |
| Call left of the needle | ⌘⇧Left |
| Call right of the needle | ⌘⇧Right |
| Mute | ⌘M |
| Enter full screen | ⌃⌘F |
| How to play | ⌘⇧/ |

During the guess, Left and Right arrow move the needle 1 degree. Shift-arrow moves it 10. During the side call, Left, Right, L, and R choose a side. Return and Space do the main action for the screen you are on: show or hide the target, lock in, or continue after the score.

## Privacy

The app does not use the network and does not collect data. Release builds are sandboxed. Nothing about the match leaves the Mac.

## License

MIT. See [LICENSE](LICENSE).
