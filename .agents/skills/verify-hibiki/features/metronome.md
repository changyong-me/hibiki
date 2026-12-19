# Metronome

Set the tempo and beats per bar, follow the moving beat and restart after leaving the tool.

## Sub-features

- `tempo-limits` reaches 40 and 200 BPM both stopped and playing.
- `beats-per-bar` selects each meter from two through six.
- `beat-motion` advances the position during playback and clears it on stop.
- `manual-resume` retains the settings but waits for a new start after a tab change or Home.

## How to get to it (user POV)

Tap 메트로놈. Drag the BPM slider or use BPM 낮추기 and BPM 높이기.
The large number also accepts numeric entry with 완료 or a tap outside.
Choose a segment under the slider and tap 시작 or 정지.

## Driving it with XCUITest

Run `"$verify" metronome` from the [index](README.md).
`testMetronomeControlsAndManualResume` launches with `denied`.

1. Tap 메트로놈. Expect `metronome.bpm` at 120. Drag `metronome.tempo`
   to the right end (at least 198), then the left end (at most 42).
   At each end use up to two taps on `metronome.increase` or
   `metronome.decrease` if needed. Confirm 200 then 40 in the fast and slow pairs.
2. Tap 2, 3, 4, 5 and 6 in `metronome.meter`. Check the selected segment
   and matching dot count in each meter pair.
3. Tap `metronome.toggle`. Its label becomes 정지. Require a numeric
   `metronome.position` that changes within three seconds and no
   `metronome.error`. Inspect the playing pair for the lit dot.
4. Repeat the tempo sweep during playback. Tap 정지. The stopped pair must
   show position 정지. Start again, tap 건반 and return to 메트로놈.
   Check 시작, 40 BPM and meter 6.
5. Start again, press Home and reactivate. Check 시작 and 40 BPM.
   Terminate, relaunch and tap 메트로놈. Compare the last idle pair with
   both earlier ones. The defaults are 시작, 120 BPM and meter 4.

## Gotchas

The moving position is one accessibility element. A static screenshot or
a 정지 button alone cannot prove progression. Check the timed assertion in
the test report. The sweep uses the step buttons only when a drag falls
short. It does not cover typed BPM or the sound of each click.
