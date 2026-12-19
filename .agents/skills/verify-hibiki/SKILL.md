---
name: verify-hibiki
description: Verify offline tuning, piano practice, metronome controls and tab navigation in Hibiki’s iPhone UI with XCUITest on iOS Simulator.
disable-model-invocation: true
---

# Verify Hibiki

## Launch

Run from the repository root on macOS with Python 3 and full Xcode selected. Compare
`xcodebuild -version` and `swift --version` with [the toolchain pins](../../../scripts/tool-versions.env).
Check `xcrun simctl list runtimes` for `com.apple.CoreSimulator.SimRuntime.iOS-27-2`.
The helper uses the iPhone 18 Pro from [check.sh](../../../scripts/check.sh).
It selects its own UDID even when `HIBIKI_TEST_DESTINATION` is set.

```sh
verify=.agents/skills/verify-hibiki/scripts/verify.py
"$verify" tuner
```

Choose a [feature](features/README.md) before starting. Each invocation includes
Launch, Doctor, the selected journey and cleanup. Use `"$verify" all` to build
once and run all four tests serially. Assign the printed Evidence directory
to `evidence`, Work directory to `work` and Device ID to `udid` for the commands below.

The helper copies the current app, local package, project and tests, adds
captures to the UI test copy and runs the Hibiki scheme's Debug
`build-for-testing` with signing disabled. SwiftPM uses the project's locked
versions. A cold cache may require network access to fetch dependencies.
Practice runs locally with the bundled piano sound bank. No server, port,
credentials, database migration or seed import is involved.

Each run creates an empty simulator and private DerivedData. Two devices can
hold different readings at the same time. Keep audio checks serial because
they share the Mac's audio output. Never point a run at an existing phone.

## Doctor

The helper runs this read-only check automatically after launching the Debug
app with `SIMCTL_CHILD_HIBIKI_PITCH_FIXTURE=denied`. To diagnose a live run,
repeat it while Hibiki is open, using the printed Work directory.

```sh
"$verify" doctor "$work"
```

Expect the booted UDID, the installed app path, a numeric PID for
`me.changyong.Hibiki` and its data container. The executable, Debug library and
sound bank must match this build byte for byte. The probe app then closes.
XCUITest launches a fresh session. Require the feature's first UI observation
before accepting any later result. A PID alone cannot establish readiness.

Between launches the PID can disappear. XCUITest may reinstall the app, so
compare the UDID and build even when the container path changes. If a run
has exited, read the last available log and repeat the feature to run Doctor again.
A missing capture point means [NavigationTests](../../../HibikiUITests/NavigationTests.swift)
changed. Match the checkpoint to the same observation before retrying.

## Drive

Follow the [feature map](features/README.md). The runner uses
`test-without-building` and XCUITest taps, presses, swipes and Home on the
new device. Inspect each return visit and cold launch separately.

For interactive checks, use the Hibiki scheme in Xcode on another disposable
iPhone. Set `HIBIKI_PITCH_FIXTURE` in Run → Arguments → Environment Variables
for Debug only. Use `tone` for 440 Hz or `denied` for permission guidance.
[AppSession](../../../Hibiki/AppSession.swift) substitutes pitch input and
bypasses live audio-session event wiring in fixture mode. Leave the variable
unset for a separately requested live microphone check.

## Evidence

Use the printed directory under `$HOME/Library/Logs/verify-hibiki/`.
Read `instance.txt`, `build.log`, `doctor.txt` and `actions.log` for the
device, build, process, gestures and test outcome. Inspect the test report
and exported attachments even on a passing run.

```sh
xcrun xcresulttool get test-results tests --path "$evidence/Hibiki.xcresult"
python3 - "$evidence/attachments/manifest.json" <<'PY'
import json, sys
for case in json.load(open(sys.argv[1])):
    print(case["testIdentifier"])
    for item in sorted(case["attachments"], key=lambda a: a["timestamp"]):
        print(item["suggestedHumanReadableName"].split("_")[0], item["exportedFileName"])
PY
```

Match each test and checkpoint to its exported filename in the manifest.
Pair the `Hibiki-…-AX` accessibility tree with its `Hibiki-…-screen` screenshot.
Use the app name, visible controls and values to confirm the screen. The
manifest can list the last capture first. Use the timestamp order above
to match repeated names to actions. Compare retained state against the
fresh launch. Report only exercised paths, including any missing attachment
or failed assertion. UI feedback cannot establish audible playback, sound
quality, microphone permission changes or real pitch detection.

## Cleanup

The helper shuts down and deletes only the UDID it created and removes its
temporary project and build on success or failure. Verify the UDID is absent
from `xcrun simctl list devices`, the Work directory is gone and the Evidence
directory still contains the report and attachments.

After a hard interruption, read `instance.txt`. Confirm the device name
matches the Work directory basename and the UDID belongs to this run.
If still booted, run `xcrun simctl shutdown "$udid"`, then
`xcrun simctl delete "$udid"`. Move only the leftover Work directory to
Trash. Leave other devices, checkout files and evidence intact.

## Helpers

- `"$verify" tuner`, `"$verify" keyboard`, `"$verify" metronome` or
  `"$verify" tabs` runs one journey. `"$verify" all` runs the suite.
- `"$verify" doctor "$work"` checks the live instance without launching it.
- [Capture.swift](assets/Capture.swift) compiles into the temporary test
  target automatically.
