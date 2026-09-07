import XCTest

final class NavigationTests: XCTestCase {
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
    app.buttons["keyboard.key.36"].press(forDuration: 0.2)
    XCTAssertEqual(app.staticTexts["keyboard.notes"].label, "—")
    XCTAssertFalse(app.staticTexts["keyboard.error"].exists)
    let position = scroll.value as? String
    app.buttons["keyboard.key.40"].swipeLeft()
    XCTAssertEqual(scroll.value as? String, position)
    scroll.adjust(toNormalizedSliderPosition: 1)
    XCTAssertTrue(app.buttons["keyboard.key.95"].waitForExistence(timeout: 5))
    app.buttons["keyboard.key.95"].tap()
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
