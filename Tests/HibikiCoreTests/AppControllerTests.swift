import HibikiCore
import Testing

@MainActor
struct AppControllerTests {
  @Test func newSessionStartsOnPitchMonitor() {
    let app = AppController()
    #expect(app.selectedTool == .pitchMonitor)
  }
  @Test func selectingEachToolChangesTheVisibleTool() {
    let app = AppController()
    app.select(.keyboard)
    #expect(app.selectedTool == .keyboard)
    app.select(.metronome)
    #expect(app.selectedTool == .metronome)
    app.select(.pitchMonitor)
    #expect(app.selectedTool == .pitchMonitor)
  }
  @Test func selectionSurvivesAppInactivityAndResetsForANewSession() {
    let app = AppController()
    app.select(.metronome)
    app.setActive(false)
    app.setActive(true)
    #expect(app.selectedTool == .metronome)
    #expect(AppController().selectedTool == .pitchMonitor)
  }
}
