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
  @Test func playingMetronomeKeepsScreenAwakeUntilStopped() throws {
    let app = AppController(metronomeOutput: try MetronomeAudioOutput(offline: true))
    app.select(.metronome)
    app.setActive(true)
    #expect(!app.keepsScreenAwake)
    app.startMetronome()
    #expect(app.keepsScreenAwake)
    app.stopMetronome()
    #expect(!app.keepsScreenAwake)
    app.startMetronome()
    app.select(.keyboard)
    #expect(!app.keepsScreenAwake)
    app.select(.metronome)
    app.startMetronome()
    app.setActive(false)
    #expect(!app.keepsScreenAwake)
    app.setActive(true)
    app.startMetronome()
    app.interruptionBegan()
    #expect(!app.keepsScreenAwake)
    app.interruptionEnded(shouldResume: true)
    #expect(!app.keepsScreenAwake)
    app.startMetronome()
    #expect(app.keepsScreenAwake)
    app.audioRouteChanged()
    #expect(!app.keepsScreenAwake)
  }
  @Test func measuringTunerKeepsScreenAwakeOnlyWhileVisibleAndActive() {
    let input = TestPitchInput()
    let app = AppController(pitchInput: input)
    #expect(!app.keepsScreenAwake)
    app.setActive(true)
    #expect(app.keepsScreenAwake)
    app.select(.keyboard)
    #expect(!app.keepsScreenAwake)
    app.select(.pitchMonitor)
    #expect(app.keepsScreenAwake)
    app.setActive(false)
    #expect(!app.keepsScreenAwake)
    app.setActive(true)
    app.interruptionBegan()
    #expect(!app.keepsScreenAwake)
    app.interruptionEnded(shouldResume: true)
    #expect(app.keepsScreenAwake)
  }
  @Test func deniedMicrophoneDoesNotKeepScreenAwake() {
    let input = TestPitchInput()
    input.permission = .denied
    let app = AppController(pitchInput: input)
    app.setActive(true)
    #expect(!app.keepsScreenAwake)
  }
}
