import XCTest

final class NavigationTests: XCTestCase {
  @MainActor
  func testLaunchAndNavigateAllTabs() {
    let app = XCUIApplication()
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
