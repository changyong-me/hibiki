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
    app.metronome.start()
    #expect(app.keepsScreenAwake)
    app.metronome.stop()
    #expect(!app.keepsScreenAwake)
    app.metronome.start()
    app.select(.keyboard)
    #expect(!app.keepsScreenAwake)
    app.select(.metronome)
    app.metronome.start()
    app.setActive(false)
    #expect(!app.keepsScreenAwake)
    app.setActive(true)
    app.metronome.start()
    app.interruptionBegan()
    #expect(!app.keepsScreenAwake)
    app.interruptionEnded()
    #expect(!app.keepsScreenAwake)
    app.metronome.start()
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
    app.interruptionEnded()
    #expect(app.keepsScreenAwake)
  }
  @Test func returningToForegroundRecoversFromAnInterruptionThatNeverEnded() throws {
    let input = TestPitchInput()
    let piano = try PianoAudioOutput(offline: true)
    let app = AppController(
      pitchInput: input, keyboardOutput: piano,
      metronomeOutput: try MetronomeAudioOutput(offline: true))
    app.setActive(true)
    app.interruptionBegan()
    app.select(.keyboard)
    app.keyboard.press(69, touch: 1)
    #expect(app.keyboard.pressedNotes.isEmpty)
    app.select(.metronome)
    app.metronome.start()
    #expect(!app.metronome.isPlaying)
    app.select(.pitchMonitor)
    #expect(!input.isRunning)

    app.setActive(false)
    app.setActive(true)
    #expect(input.isRunning)
    app.select(.keyboard)
    #expect(app.keyboard.pressedNotes.isEmpty)
    app.keyboard.press(69, touch: 1)
    #expect(app.keyboard.pressedNotes == [69])
    #expect(try piano.render(seconds: 0.1).contains { abs($0) > 0.001 })
    app.keyboard.release(touch: 1)
    app.select(.metronome)
    #expect(!app.metronome.isPlaying)
    app.metronome.start()
    #expect(app.metronome.isPlaying)
    #expect(app.metronome.errorMessage == nil)
  }
  @Test func deniedMicrophoneDoesNotKeepScreenAwake() {
    let input = TestPitchInput()
    input.permission = .denied
    let app = AppController(pitchInput: input)
    app.setActive(true)
    #expect(!app.keepsScreenAwake)
  }
}
