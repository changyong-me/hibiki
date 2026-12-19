# Tuner

Read a reference pitch and find the microphone instructions when access is off.

## Sub-features

- `concert-a` shows the note, frequency and deviation for a steady tone.
- `return-to-tuner` resumes the reading after visiting the piano.
- `permission-guidance` replaces the reading with instructions and leaves other tools available.

## How to get to it (user POV)

Open Hibiki or tap 튜너 from another tab. With access denied, find 설정 열기
under the microphone message.

## Driving it with XCUITest

Run `"$verify" tuner` from the [index](README.md).
`testPitchInputAndPermissionGuidance` launches twice.

1. With `tone`, wait up to five seconds for `pitch.note` to read A4.
   Compare `pitch.frequency` (440.0 Hz) with `pitch.ruler` (A4, 0센트).
   Inspect the note and tone pairs for the centered pointer.
2. Tap 건반 and then 튜너. Read A4 again in the second note pair.
3. Relaunch with `denied`. Check `pitch.permission` and 설정 열기.
   In the denied pair confirm both `pitch.note` and `pitch.frequency` are absent.
4. Tap 메트로놈. The tempo pair must show `metronome.bpm`.

## Gotchas

The ruler speaks cents through accessibility. The visual dial omits them.
The Debug tone feeds pitch samples directly. It cannot prove microphone
capture or tuning accuracy. The denied journey checks the Settings button
without opening Settings or changing device permissions.
