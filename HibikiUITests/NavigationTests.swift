import XCTest

final class NavigationTests: XCTestCase {
  @MainActor
  func testMetronomeControlsAndManualResume() {
    let app = XCUIApplication()
    app.launchEnvironment["HIBIKI_PITCH_FIXTURE"] = "denied"
    app.launch()
    app.tabBars.buttons["메트로놈"].tap()
    let bpm = app.staticTexts["metronome.bpm"]
    XCTAssertTrue(bpm.waitForExistence(timeout: 5))
    XCTAssertEqual(bpm.label, "120")
    let tempo = app.sliders["metronome.tempo"]
    tempo.adjust(toNormalizedSliderPosition: 1)
    XCTAssertGreaterThanOrEqual(Int(bpm.label) ?? 0, 198)
    for _ in 0..<2 where bpm.label != "200" {
      app.buttons["metronome.increase"].tap()
    }
    XCTAssertEqual(bpm.label, "200")
    tempo.adjust(toNormalizedSliderPosition: 0)
    XCTAssertLessThanOrEqual(Int(bpm.label) ?? 201, 42)
    for _ in 0..<2 where bpm.label != "40" {
      app.buttons["metronome.decrease"].tap()
    }
    XCTAssertEqual(bpm.label, "40")
    assertMeterChoices(app)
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
    tempo.adjust(toNormalizedSliderPosition: 1)
    XCTAssertGreaterThanOrEqual(Int(bpm.label) ?? 0, 198)
    for _ in 0..<2 where bpm.label != "200" {
      app.buttons["metronome.increase"].tap()
    }
    XCTAssertEqual(bpm.label, "200")
    XCTAssertEqual(toggle.label, "정지")
    tempo.adjust(toNormalizedSliderPosition: 0)
    XCTAssertLessThanOrEqual(Int(bpm.label) ?? 201, 42)
    for _ in 0..<2 where bpm.label != "40" {
      app.buttons["metronome.decrease"].tap()
    }
    XCTAssertEqual(bpm.label, "40")
    toggle.tap()
    XCTAssertEqual(position.value as? String, "정지")
    assertMetronomeResume(app)
  }

  @MainActor
  private func assertMeterChoices(_ app: XCUIApplication) {
    for meter in ["2", "3", "4", "5", "6"] {
      app.segmentedControls["metronome.meter"].buttons[meter].tap()
      XCTAssertEqual(selectedMeter(app), meter)
    }
  }

  @MainActor
  private func selectedMeter(_ app: XCUIApplication) -> String? {
    app.segmentedControls["metronome.meter"].buttons.allElementsBoundByIndex
      .first { $0.isSelected }?.label
  }

  @MainActor
  private func assertMetronomeResume(_ app: XCUIApplication) {
    let toggle = app.buttons["metronome.toggle"]
    let bpm = app.staticTexts["metronome.bpm"]
    toggle.tap()
    app.tabBars.buttons["건반"].tap()
    app.tabBars.buttons["메트로놈"].tap()
    XCTAssertEqual(toggle.label, "시작")
    XCTAssertEqual(bpm.label, "40")
    XCTAssertEqual(selectedMeter(app), "6")
    toggle.tap()
    XCUIDevice.shared.press(.home)
    app.activate()
    XCTAssertEqual(toggle.label, "시작")
    XCTAssertEqual(bpm.label, "40")
    app.terminate()
    app.launch()
    app.tabBars.buttons["메트로놈"].tap()
    XCTAssertEqual(bpm.label, "120")
    XCTAssertEqual(selectedMeter(app), "4")
    XCTAssertEqual(toggle.label, "시작")
  }

  @MainActor
  func testKeyboardRangeAndSessionPosition() {
    let app = XCUIApplication()
    app.launchEnvironment["HIBIKI_PITCH_FIXTURE"] = "denied"
    app.launch()
    app.tabBars.buttons["건반"].tap()
    let middle = app.buttons["keyboard.key.66"]
    XCTAssertTrue(middle.waitForExistence(timeout: 5))
    let scroll = app.scrollViews["keyboard.keys"]
    XCTAssertEqual(scroll.value as? String, "50%")
    for _ in 0..<6 { scroll.swipeRight() }
    XCTAssertTrue(app.buttons["keyboard.key.36"].waitForExistence(timeout: 5))
    assertHeldKey(app, midi: 36, label: "C2")
    XCTAssertEqual(app.buttons["keyboard.key.36"].value as? String, "해제")
    XCTAssertFalse(app.staticTexts["keyboard.error"].exists)
    for _ in 0..<6 { scroll.swipeLeft() }
    XCTAssertTrue(app.buttons["keyboard.key.95"].waitForExistence(timeout: 5))
    assertHeldKey(app, midi: 95, label: "B6")
    XCTAssertFalse(app.staticTexts["keyboard.error"].exists)
    let end = scroll.value as? String
    app.tabBars.buttons["튜너"].tap()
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
        app.buttons["keyboard.key.\(midi)"].value as? String == "눌림"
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
    let ruler = app.descendants(matching: .any)["pitch.ruler"]
    XCTAssertEqual(ruler.value as? String, "A4, 0센트")
    app.tabBars.buttons["건반"].tap()
    app.tabBars.buttons["튜너"].tap()
    XCTAssertTrue(app.staticTexts["pitch.note"].wait(for: \.label, toEqual: "A4", timeout: 5))
    app.terminate()
    app.launchEnvironment["HIBIKI_PITCH_FIXTURE"] = "denied"
    app.launch()
    XCTAssertTrue(app.staticTexts["pitch.permission"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["설정 열기"].exists)
    XCTAssertFalse(app.staticTexts["pitch.note"].exists)
    XCTAssertFalse(app.staticTexts["pitch.frequency"].exists)
    app.tabBars.buttons["메트로놈"].tap()
    XCTAssertTrue(app.staticTexts["metronome.bpm"].exists)
  }

  @MainActor
  func testLaunchAndNavigateAllTabs() {
    let app = XCUIApplication()
    app.launchEnvironment["HIBIKI_PITCH_FIXTURE"] = "denied"
    app.launch()

    XCTAssertTrue(app.staticTexts["pitch.permission"].waitForExistence(timeout: 5))
    let tabs = app.tabBars.buttons
    XCTAssertEqual(tabs.count, 3)
    XCTAssertEqual(tabs.element(boundBy: 0).label, "튜너")
    XCTAssertEqual(tabs.element(boundBy: 1).label, "건반")
    XCTAssertEqual(tabs.element(boundBy: 2).label, "메트로놈")

    tabs["건반"].tap()
    XCTAssertTrue(app.scrollViews["keyboard.keys"].exists)
    tabs["메트로놈"].tap()
    XCTAssertTrue(app.staticTexts["metronome.bpm"].exists)

    XCUIDevice.shared.press(.home)
    app.activate()
    XCTAssertTrue(app.staticTexts["metronome.bpm"].exists)
    XCTAssertTrue(tabs["튜너"].wait(for: \.isHittable, toEqual: true, timeout: 5))
    tabs["튜너"].tap()
    XCTAssertTrue(app.staticTexts["pitch.permission"].exists)

    tabs["건반"].tap()
    app.terminate()
    app.launch()
    XCTAssertTrue(app.staticTexts["pitch.permission"].waitForExistence(timeout: 5))
  }
}
