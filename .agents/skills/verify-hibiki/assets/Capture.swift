import XCTest

extension NavigationTests {
  @MainActor
  func capture(_ app: XCUIApplication, _ step: String) {
    XCTAssertEqual(app.state, .runningForeground)
    let name = "Hibiki-\(step)"
    let tree = XCTAttachment(string: app.debugDescription)
    tree.name = "\(name)-AX"
    let screen = XCTAttachment(screenshot: app.screenshot())
    screen.name = "\(name)-screen"
    for item in [tree, screen] {
      item.lifetime = .keepAlways
      add(item)
    }
  }
}
