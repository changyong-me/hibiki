import HibikiCore
import SwiftUI

@main
struct HibikiApp: App {
  @State private var controller = AppController()

  var body: some Scene {
    WindowGroup {
      ToolTabs(controller: controller)
    }
  }
}
