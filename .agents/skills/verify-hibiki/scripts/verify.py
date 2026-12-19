#!/usr/bin/env python3
"""Run Hibiki's XCUITest journeys on a disposable iPhone and keep the evidence."""

import argparse
import filecmp
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile

SKILL = Path(__file__).resolve().parents[1]
ROOT = SKILL.parents[2]
BUNDLE = "me.changyong.Hibiki"
APP = "dd/Build/Products/Debug-iphonesimulator/Hibiki.app"
TESTS = {
    "tuner": "testPitchInputAndPermissionGuidance",
    "keyboard": "testKeyboardRangeAndSessionPosition",
    "metronome": "testMetronomeControlsAndManualResume",
    "tabs": "testLaunchAndNavigateAllTabs",
}

# Attach evidence after existing observations, without editing the working tree.
# Repeated assertions (e.g. before and after Home) get separate attachments.
CHECKPOINTS = {
    r'XCTAssertTrue(app.staticTexts["pitch.note"].wait(for: \.label, toEqual: "A4", timeout: 5))': "note",
    'XCTAssertEqual(ruler.value as? String, "A4, 0센트")': "tone",
    'XCTAssertFalse(app.staticTexts["pitch.frequency"].exists)': "denied",
    'XCTAssertTrue(app.staticTexts["metronome.bpm"].exists)': "tempo",
    'XCTAssertTrue(app.staticTexts["pitch.permission"].waitForExistence(timeout: 5))': "permission",
    'XCTAssertTrue(app.scrollViews["keyboard.keys"].exists)': "keys",
    'XCTAssertTrue(app.staticTexts["pitch.permission"].exists)': "return",
    'XCTAssertEqual(scroll.value as? String, "50%")': "center",
    'XCTAssertFalse(app.staticTexts["keyboard.error"].exists)': "release",
    'XCTAssertEqual(scroll.value as? String, end)': "retained",
    'XCTAssertEqual(bpm.label, "200")': "fast",
    'XCTAssertEqual(bpm.label, "40")': "slow",
    'XCTAssertEqual(selectedMeter(app), meter)': "meter",
    'XCTAssertFalse(app.staticTexts["metronome.error"].exists)': "playing",
    'XCTAssertEqual(position.value as? String, "정지")': "stopped",
    'XCTAssertEqual(toggle.label, "시작")': "idle",
}


def stage(work):
    for folder in ("Hibiki.xcodeproj", "Hibiki", "HibikiTests", "HibikiUITests", "Packages/HibikiCore"):
        shutil.copytree(ROOT / folder, work / folder,
                        ignore=shutil.ignore_patterns("xcuserdata", ".build", ".swiftpm"))
    ui = work / "HibikiUITests"
    shutil.copy(SKILL / "assets/Capture.swift", ui)
    source = ui / "NavigationTests.swift"
    lines = source.read_text().splitlines()
    missing = CHECKPOINTS.keys() - {line.strip() for line in lines}
    if missing:
        raise SystemExit(f"Update the capture points in verify.py for {missing}")
    with source.open("w") as output:
        for line in lines:
            print(line, file=output)
            step = CHECKPOINTS.get(line.strip())
            if step:
                indent = line[:line.index(line.lstrip())]
                print(f'{indent}capture(app, "{step}")', file=output)


def sim(*args, **kwargs):
    return subprocess.check_output(["xcrun", "simctl", *args], text=True, **kwargs).strip()


def doctor(work):
    if not (work / "udid").is_file():
        raise SystemExit(f"No active run at {work}. Use the Work path printed during launch.")
    udid = (work / "udid").read_text().strip()
    if f"({udid}) (Booted)" not in sim("list", "devices", "available"):
        raise SystemExit(f"Simulator {udid} is not booted")
    installed = Path(sim("get_app_container", udid, BUNDLE, "app"))
    built = work / APP
    for name in ("Hibiki", "Hibiki.debug.dylib", "HibikiCore_HibikiCore.bundle/YDP-GrandPiano-20160804.sf2"):
        if not filecmp.cmp(built / name, installed / name, shallow=False):
            raise SystemExit(f"Installed {name} differs from the Debug build")
    for line in sim("spawn", udid, "launchctl", "list").splitlines():
        if f"UIKitApplication:{BUNDLE}[" in line and line.split()[0].isdigit():
            data = sim("get_app_container", udid, BUNDLE, "data")
            return f"{udid} {installed} PID {line.split()[0]}\n{data}"
    raise SystemExit(f"{BUNDLE} is not running on {udid}")


def drive(feature, work, out, build):
    suite = "HibikiUITests/NavigationTests"
    target = suite if feature == "all" else f"{suite}/{TESTS[feature]}"
    result = out / "Hibiki.xcresult"
    command = build + [f"-only-testing:{target}", "-resultBundlePath", result, "test-without-building"]
    with (out / "actions.log").open("w") as log:
        test = subprocess.run(command, cwd=work, stdout=log, stderr=subprocess.STDOUT)
    attachments = out / "attachments"
    if result.exists():
        subprocess.run(["xcrun", "xcresulttool", "export", "attachments", "--path", result,
                        "--output-path", attachments], check=True, stdout=subprocess.DEVNULL)
    test.check_returncode()
    manifest = json.loads((attachments / "manifest.json").read_text())
    expected = TESTS.values() if feature == "all" else [TESTS[feature]]
    for method in expected:
        files = [item for case in manifest if method in case["testIdentifier"]
                 for item in case["attachments"]]
        for kind in ("-AX", "-screen"):
            if not any(kind in item["suggestedHumanReadableName"] for item in files):
                raise SystemExit(f"Missing {kind} evidence for {method}. Check actions.log.")
        print(f"{method} passed, {len(files)} attachments")


def run(feature, work, out):
    stage(work)
    udid = sim("create", work.name, "com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro",
               "com.apple.CoreSimulator.SimRuntime.iOS-27-2")
    try:
        (work / "udid").write_text(udid + "\n")
        (out / "instance.txt").write_text(f"{feature} {work} {udid}\n")
        print(f"Work: {work}  Device: {udid}", flush=True)
        sim("boot", udid)
        build = ["xcodebuild", "-project", "Hibiki.xcodeproj", "-scheme", "Hibiki",
                 "-destination", f"platform=iOS Simulator,id={udid}", "-derivedDataPath", str(work / "dd"),
                 "-parallel-testing-enabled", "NO", "-skipPackageUpdates",
                 "-onlyUsePackageVersionsFromResolvedFile", "CODE_SIGNING_ALLOWED=NO"]
        with (out / "build.log").open("w") as log:
            subprocess.run(build + ["build-for-testing"], cwd=work, stdout=log,
                           stderr=subprocess.STDOUT, check=True)
        sim("bootstatus", udid)
        sim("install", udid, work / APP)
        sim("launch", udid, BUNDLE, env=dict(os.environ, SIMCTL_CHILD_HIBIKI_PITCH_FIXTURE="denied"))
        status = doctor(work)
        print(status, flush=True)
        (out / "doctor.txt").write_text(status + "\n")
        sim("terminate", udid, BUNDLE)

        drive(feature, work, out, build)
    finally:
        subprocess.run(["xcrun", "simctl", "shutdown", udid], check=False)
        sim("delete", udid)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=[*TESTS, "all", "doctor"])
    parser.add_argument("work", nargs="?", type=Path)
    args = parser.parse_args()
    if args.action == "doctor":
        if not args.work:
            parser.error("doctor needs the active Work path")
        print(doctor(args.work))
    else:
        if args.work:
            parser.error("Only doctor takes a Work path")
        signal.signal(signal.SIGTERM, signal.default_int_handler)
        logs = Path.home() / "Library/Logs/verify-hibiki"
        logs.mkdir(parents=True, exist_ok=True)
        evidence = Path(tempfile.mkdtemp(prefix=args.action + "-", dir=logs))
        print(f"Evidence: {evidence}", flush=True)
        with tempfile.TemporaryDirectory(prefix="verify-hibiki-") as directory:
            run(args.action, Path(directory), evidence)
        print(f"Finished: {evidence}")
