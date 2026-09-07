import XCTest

final class NavigationTests: XCTestCase {
  @MainActor
  func testMetronomeControlsAndManualResume() {
    let app = XCUIApplication()
    app.launchEnvironment["HIBIKI_PITCH_FIXTURE"] = "denied"
    app.launch()
    app.tabBars.buttons["메트로놈"].tap()
    let bpm = app.buttons["metronome.bpm"]
    XCTAssertTrue(bpm.waitForExistence(timeout: 5))
    XCTAssertEqual(bpm.value as? String, "120")
    app.buttons["metronome.increase"].tap()
    XCTAssertEqual(bpm.value as? String, "121")
    app.buttons["metronome.decrease"].tap()
    XCTAssertEqual(bpm.value as? String, "120")
    app.buttons["metronome.increase"].press(forDuration: 1.5)
    XCTAssertGreaterThan(Int(bpm.value as? String ?? "0") ?? 0, 121)
    enterBPM("200", app: app)
    XCTAssertEqual(bpm.value as? String, "200")
    app.buttons["metronome.increase"].press(forDuration: 1)
    XCTAssertEqual(bpm.value as? String, "200")
    enterBPM("201", app: app)
    XCTAssertTrue(app.alerts["BPM을 확인하세요"].waitForExistence(timeout: 2))
    app.alerts.buttons["확인"].tap()
    XCTAssertEqual(bpm.value as? String, "200")
    enterBPM("40", app: app)
    app.buttons["metronome.decrease"].press(forDuration: 1)
    XCTAssertEqual(bpm.value as? String, "40")
    for meter in ["2/4", "3/4", "4/4", "6/8"] {
      app.segmentedControls.buttons[meter].tap()
      XCTAssertTrue(app.segmentedControls.buttons[meter].isSelected)
    }
    let toggle = app.buttons["metronome.toggle"]
    toggle.tap()
    XCTAssertEqual(toggle.label, "정지")
    let position = app.otherElements["metronome.position"]
    XCTAssertTrue(position.waitForExistence(timeout: 3))
    let initialPosition = position.value as? String ?? ""
    XCTAssertNotNil(Int(initialPosition))
    let beat = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "value != %@", initialPosition), object: position)
    XCTAssertEqual(XCTWaiter.wait(for: [beat], timeout: 3), .completed)
    XCTAssertFalse(app.staticTexts["metronome.error"].exists)
    app.buttons["metronome.increase"].tap()
    XCTAssertEqual(bpm.value as? String, "41")
    XCTAssertEqual(toggle.label, "정지")
    app.buttons["metronome.decrease"].tap()
    XCTAssertEqual(bpm.value as? String, "40")
    toggle.tap()
    XCTAssertEqual(position.value as? String, "정지")
    assertMetronomeResume(app)
  }

  @MainActor
  private func assertMetronomeResume(_ app: XCUIApplication) {
    let toggle = app.buttons["metronome.toggle"]
    let bpm = app.buttons["metronome.bpm"]
    toggle.tap()
    app.tabBars.buttons["건반"].tap()
    app.tabBars.buttons["메트로놈"].tap()
    XCTAssertEqual(toggle.label, "시작")
    XCTAssertEqual(bpm.value as? String, "40")
    XCTAssertTrue(app.segmentedControls.buttons["6/8"].isSelected)
    toggle.tap()
    XCUIDevice.shared.press(.home)
    app.activate()
    XCTAssertEqual(toggle.label, "시작")
    XCTAssertEqual(bpm.value as? String, "40")
    app.terminate()
    app.launch()
    app.tabBars.buttons["메트로놈"].tap()
    XCTAssertEqual(bpm.value as? String, "120")
    XCTAssertTrue(app.segmentedControls.buttons["4/4"].isSelected)
    XCTAssertEqual(toggle.label, "시작")
  }

  @MainActor
  private func enterBPM(_ value: String, app: XCUIApplication) {
    app.buttons["metronome.bpm"].tap()
    let field = app.alerts.textFields.firstMatch
    let old = field.value as? String ?? ""
    field.tap()
    field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count) + value)
    app.alerts.buttons["적용"].tap()
  }

  @MainActor
  func testKeyboardRangeAndSessionPosition() {
    let app = XCUIApplication()
    app.launchEnvironment["HIBIKI_PITCH_FIXTURE"] = "denied"
    app.launch()
    app.tabBars.buttons["건반"].tap()
    let middle = app.buttons["keyboard.key.66"]
    XCTAssertTrue(middle.waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["2옥"].exists)
    let scroll = app.sliders["keyboard.scroll"]
    XCTAssertEqual(scroll.value as? String, "50%")
    scroll.adjust(toNormalizedSliderPosition: 0)
    XCTAssertTrue(app.buttons["keyboard.key.36"].waitForExistence(timeout: 5))
    assertHeldKey(app, midi: 36, label: "0옥 도")
    XCTAssertEqual(app.staticTexts["keyboard.notes"].label, "—")
    XCTAssertFalse(app.staticTexts["keyboard.error"].exists)
    let position = scroll.value as? String
    app.buttons["keyboard.key.40"].swipeLeft()
    XCTAssertEqual(scroll.value as? String, position)
    scroll.adjust(toNormalizedSliderPosition: 1)
    XCTAssertTrue(app.buttons["keyboard.key.95"].waitForExistence(timeout: 5))
    assertHeldKey(app, midi: 95, label: "4옥 시")
    XCTAssertFalse(app.staticTexts["keyboard.error"].exists)
    let end = scroll.value as? String
    app.tabBars.buttons["피치 모니터"].tap()
    app.tabBars.buttons["건반"].tap()
    XCTAssertEqual(scroll.value as? String, end)
    XCUIDevice.shared.press(.home)
    app.activate()
    XCTAssertEqual(scroll.value as? String, end)
    app.terminate()
    app.launch()
    app.tabBars.buttons["건반"].tap()
    XCTAssertEqual(scroll.value as? String, "50%")
  }

  @MainActor
  private func assertHeldKey(_ app: XCUIApplication, midi: Int, label: String) {
    let observed = expectation(description: "Held key displays \(label)")
    let timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { timer in
      let matched = MainActor.assumeIsolated {
        app.staticTexts["keyboard.notes"].label == label
      }
      if matched {
        observed.fulfill()
        timer.invalidate()
      }
    }
    app.buttons["keyboard.key.\(midi)"].press(forDuration: 1.5)
    timer.invalidate()
    wait(for: [observed], timeout: 0.2)
  }

  @MainActor
  func testPitchInputAndPermissionGuidance() {
    let app = XCUIApplication()
    app.launchEnvironment["HIBIKI_PITCH_FIXTURE"] = "tone"
    app.launch()
    XCTAssertTrue(app.staticTexts["pitch.note"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["pitch.note"].wait(for: \.label, toEqual: "A4", timeout: 5))
    XCTAssertEqual(app.staticTexts["pitch.frequency"].label, "440.0 Hz")
    app.tabBars.buttons["건반"].tap()
    app.tabBars.buttons["피치 모니터"].tap()
    XCTAssertTrue(app.staticTexts["pitch.note"].wait(for: \.label, toEqual: "A4", timeout: 5))
    app.terminate()
    app.launchEnvironment["HIBIKI_PITCH_FIXTURE"] = "denied"
    app.launch()
    XCTAssertTrue(app.staticTexts["pitch.permission"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["설정 열기"].exists)
    app.tabBars.buttons["메트로놈"].tap()
    XCTAssertTrue(app.navigationBars["메트로놈"].exists)
  }

  @MainActor
  func testLaunchAndNavigateAllTabs() {
    let app = XCUIApplication()
    app.launchEnvironment["HIBIKI_PITCH_FIXTURE"] = "denied"
    app.launch()

    XCTAssertTrue(app.navigationBars["피치 모니터"].waitForExistence(timeout: 5))
    let tabs = app.tabBars.buttons
    XCTAssertEqual(tabs.count, 3)
    XCTAssertEqual(tabs.element(boundBy: 0).label, "피치 모니터")
    XCTAssertEqual(tabs.element(boundBy: 1).label, "건반")
    XCTAssertEqual(tabs.element(boundBy: 2).label, "메트로놈")

    tabs["건반"].tap()
    XCTAssertTrue(app.navigationBars["건반"].exists)
    tabs["메트로놈"].tap()
    XCTAssertTrue(app.navigationBars["메트로놈"].exists)

    XCUIDevice.shared.press(.home)
    app.activate()
    XCTAssertTrue(app.navigationBars["메트로놈"].exists)
    XCTAssertTrue(tabs["피치 모니터"].wait(for: \.isHittable, toEqual: true, timeout: 5))
    tabs["피치 모니터"].tap()
    XCTAssertTrue(app.navigationBars["피치 모니터"].exists)

    tabs["건반"].tap()
    app.terminate()
    app.launch()
    XCTAssertTrue(app.navigationBars["피치 모니터"].waitForExistence(timeout: 5))
  }
}
