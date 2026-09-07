import Foundation
import HibikiCore
import Testing

@MainActor
struct PitchMonitorTests {
  @Test func smallWobblesAreSmoothedAndNewNotesUpdateImmediately() {
    let input = TestPitchInput()
    let app = AppController(pitchInput: input)
    app.setActive(true)
    input.send(frequency: 440, amplitude: 0.1)
    input.send(frequency: 441.27, amplitude: 0.1)
    #expect(app.pitch.cents > 0 && app.pitch.cents < 3)
    input.send(frequency: 659.255, amplitude: 0.1)
    #expect(app.pitch.noteName == "E5")
    #expect(abs(app.pitch.cents) < 1)
  }

  @Test func silenceHoldsHalfASecondAndValidInputReturnsImmediately() {
    var time = 0.0
    let input = TestPitchInput()
    let app = AppController(pitchInput: input, now: { time })
    app.setActive(true)
    input.send(frequency: 440, amplitude: 0.1)
    time = 0.1
    input.send(frequency: 440, amplitude: 0)
    let position = app.pitch.position
    time = 0.599
    app.advanceTime()
    #expect(app.pitch.noteName == "A4")
    time = 0.6
    app.advanceTime()
    #expect(app.pitch.noteName == "—")
    #expect(app.pitch.isFaded)
    #expect(app.pitch.position == position)
    input.send(frequency: 659.255, amplitude: 0.1)
    #expect(app.pitch.noteName == "E5")
    #expect(!app.pitch.isFaded)
    time = 1
    input.send(frequency: 0, amplitude: 0.1)
    time = 1.2
    input.send(frequency: 440, amplitude: 0.1)
    #expect(app.pitch.noteName == "A4")
  }

  @Test func permissionAndLifecycleControlMicrophone() async {
    let input = TestPitchInput()
    input.permission = .denied
    let app = AppController(pitchInput: input)
    app.setActive(true)
    #expect(!input.isRunning)
    #expect(app.pitch.permission == .denied)
    app.select(.keyboard)
    #expect(app.selectedTool == .keyboard)
    input.permission = .granted
    app.select(.pitchMonitor)
    #expect(input.isRunning)
    app.interruptionBegan()
    #expect(!input.isRunning)
    app.audioRouteChanged()
    #expect(!input.isRunning)
    app.interruptionEnded(shouldResume: false)
    #expect(input.isRunning)
    app.setActive(false)
    #expect(!input.isRunning)
    app.interruptionEnded(shouldResume: true)
    #expect(!input.isRunning)
    app.setActive(true)
    #expect(input.isRunning)
    app.select(.metronome)
    app.audioRouteChanged()
    #expect(!input.isRunning)
    app.select(.pitchMonitor)
    input.permission = .denied
    app.setActive(false)
    app.setActive(true)
    #expect(!input.isRunning)
    #expect(app.pitch.permission == .denied)
  }

  @Test func uncertainInputHoldsAndPermissionRequestResumesOnlySelectedPitch() async {
    var time = 0.0
    let input = TestPitchInput()
    input.permission = .undetermined
    let app = AppController(pitchInput: input, now: { time })
    app.setActive(true)
    for _ in 0..<10 { await Task.yield() }
    #expect(app.pitch.permission == .granted)
    #expect(input.isRunning)
    input.send(frequency: 440, amplitude: 0.1)
    time = 0.1
    input.handler?(PitchSample(frequency: 880, amplitude: 0.2, confidence: 0.1))
    time = 0.59
    app.advanceTime()
    #expect(app.pitch.noteName == "A4")
    input.send(frequency: 659.255, amplitude: 0.1)
    #expect(app.pitch.noteName == "E5")
    #expect(app.pitch.neighboringNotes == ["D5", "D♯5", "E5", "F5", "F♯5"])
    app.select(.keyboard)
    input.send(frequency: 440, amplitude: 0.1)
    #expect(app.pitch.noteName == "—")
    app.interruptionBegan()
    app.select(.pitchMonitor)
    #expect(!input.isRunning)
    app.interruptionEnded(shouldResume: true)
    #expect(input.isRunning)
  }

  @Test func injectedPitchToolUsesTheVisibleDisplayState() {
    let input = TestPitchInput()
    let pitch = PitchMonitor(input: input, now: { 0 })
    let app = AppController(tools: [.pitchMonitor: pitch])
    app.setActive(true)
    input.send(frequency: 440, amplitude: 0.1)
    #expect(app.pitch.noteName == "A4")
  }

  @Test func validMicrophoneInputDisplaysConcertA() {
    let input = TestPitchInput()
    let app = AppController(pitchInput: input)
    app.setActive(true)
    input.send(frequency: 440, amplitude: 0.1)
    #expect(app.pitch.noteName == "A4")
    #expect(app.pitch.frequency == 440)
    #expect(app.pitch.cents == 0)
  }
}

@MainActor
final class TestPitchInput: PitchInput {
  var permission: MicrophonePermission = .granted
  var isRunning = false
  var handler: (@MainActor (PitchSample) -> Void)?
  func requestPermission() async -> MicrophonePermission {
    permission = .granted
    return permission
  }
  func start(handler: @escaping @MainActor (PitchSample) -> Void) throws {
    self.handler = handler
    isRunning = true
  }
  func stop() { isRunning = false }
  func send(frequency: Double, amplitude: Double) {
    handler?(PitchSample(frequency: frequency, amplitude: amplitude))
  }
}
