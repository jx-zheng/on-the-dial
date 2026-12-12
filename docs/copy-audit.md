# Copy audit

Rules adapted from DeRonin_'s Anti-Slop Protocol for this app's UI copy, cards, and README. Buttons keep ordinary verbs (Start, Done, Undo, Next). The scan covers string literals under `App/`, `README.md`, and both card packs.

| Before | After |
| --- | --- |
| A short clue is easier to enjoy. | A short clue is easier to place. |
| Needle 42 toward the right. | Needle at 0.42. |
| Undo rewinds the last round: scores, whose turn it is, catch-up or sudden-death state, and the deck position. | Undo steps back one moment. From the score it returns to the side call, then to the guess. |
| Undo Last Round | Undo |
| There is no network, no account, and no analytics. | There is no network. Accounts are not part of the app. Nothing is sent off the machine. |
| Speech just right | Speech the right length |
| No score, just a good time | No score, a good time |
| Just bumping this | Bumping this again |
| Just enjoyed the meal | Ate the meal |
| Just did the work | Did the work |
| Family sides that opened with "just" or "maybe" | Reworded so the hedge is gone (Pair only, Only you, Single page, Later on, Modest plate, Exact amount, Arrived today, Newly listed, Orchard fresh) |

Counts from the scan that ships with `CopyAuditTests`:

- Family cards scanned: 2644 pairs, both sides.
- Spicy cards scanned: 263 pairs, both sides.
- App Swift string literals and the README scanned in the same test.
- Banned hits remaining in that set: 0.
- Exclamation marks in that set: 0.
