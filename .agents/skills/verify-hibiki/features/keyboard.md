# Keyboard

Play low and high notes, then return to the same part of the keyboard.

## Sub-features

- `piano-range` reaches C2 and B6 from the middle of the keyboard.
- `key-contact` reports a held key and releases it after the finger lifts.
- `scroll-memory` keeps the visible range for this session only.

## How to get to it (user POV)

Tap 건반. Swipe the full-size piano horizontally and hold a white key below
the black keys. The miniature keyboard above it also accepts a tap or drag.

## Driving it with XCUITest

Run `"$verify" keyboard` from the [index](README.md). In portrait,
`testKeyboardRangeAndSessionPosition` uses `denied` and the bundled piano.

1. Tap 건반. Wait for `keyboard.key.66` and read `keyboard.keys` at 50%.
2. Swipe right six times on `keyboard.keys`. Hold `keyboard.key.36` (C2)
   for 1.5 seconds. The test polls for 눌림 during contact. On release
   require 해제 and no `keyboard.error`.
3. Swipe left six times. Hold `keyboard.key.95` (B6) for 1.5 seconds.
   Check 눌림, then inspect the second release pair for B6 and 해제.
   Record the scroll percentage and compare it with the 음역 overview.
4. Tap 튜너 and 건반. Press Home and reactivate Hibiki. Compare both retained
   pairs with the high-end position. Terminate, relaunch and tap 건반.
   The final center pair must return to 50%.

## Gotchas

Only visible keys appear in the tree. A faded note can remain after release.
Use the hold assertion and both release pairs to distinguish contact from
the last note. The scripted route uses swipes. It does not check the
miniature keyboard gesture or whether sound reaches the speakers.
