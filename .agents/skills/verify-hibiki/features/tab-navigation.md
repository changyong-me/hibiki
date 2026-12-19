# Tab navigation

Switch tools, leave Hibiki and return to the same tool during a practice session.

## Sub-features

- `initial-tab` starts on 튜너 with exactly three tabs in order.
- `switch-tool` shows the selected tool even with microphone access denied.
- `foreground-tab` keeps the selected tool after Home.
- `cold-launch` starts a new session on 튜너.

## How to get to it (user POV)

Launch Hibiki and use the bottom tab bar. Press Home and reopen Hibiki
to resume. Terminate the app and open it again for a new practice session.

## Driving it with XCUITest

Run `"$verify" tabs` from the [index](README.md).
`testLaunchAndNavigateAllTabs` uses `denied` throughout.

1. Wait for `pitch.permission`. Check that the tab buttons are 튜너,
   건반 and 메트로놈, in that order.
2. Tap 건반 and check `keyboard.keys` in the keys pair. Tap 메트로놈 and
   check `metronome.bpm` in the first tempo pair.
3. Press Home and activate the existing app. Read `metronome.bpm` again
   in the second tempo pair. Wait for 튜너 to become tappable.
4. Tap 튜너 and read `pitch.permission` in the return pair. Tap 건반,
   terminate, then launch. The final permission pair must show 튜너 again.

## Gotchas

The tab bar stays visible across tools. Check the content above it.
Using launch instead of activate after Home would skip the session check.
