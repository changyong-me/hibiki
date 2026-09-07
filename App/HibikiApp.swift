import HibikiCore
import SwiftUI

@main
struct HibikiApp: App {
  @State private var session = AppSession()

  var body: some Scene {
    WindowGroup {
      ToolTabs(controller: session.controller)
    }
  }
}
