import Foundation
import HibikiCore
import Testing

@MainActor
struct PitchMonitorTests {
  @Test func steadyGlideDoesNotAlternateBetweenSlowAndFastSteps() {
    let input = TestPitchInput()
    let app = AppController(pitchInput: input)
    app.setActive(true)
    var steps: [Double] = []
    for index in 0..<100 {
      let previous = app.pitch.position
      input.send(frequency: 440 * pow(2, Double(index) * 0.08 / 12), amplitude: 0.1)
      if index > 20 { steps.append(app.pitch.position - previous) }
    }
    let smallest = steps.min() ?? 0
    let largest = steps.max() ?? 0
    print("Glide steps: min=\(smallest), max=\(largest) semitones")
    #expect(smallest > 0.07 && largest < 0.09)
  }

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

  @Test func silenceHoldsOneSecondAndValidInputReturnsImmediately() {
    var time = 0.0
    let input = TestPitchInput()
    let app = AppController(pitchInput: input, now: { time })
    app.setActive(true)
    input.send(frequency: 440, amplitude: 0.1)
    time = 0.1
    input.send(frequency: 440, amplitude: 0)
    let position = app.pitch.position
    time = 1.099
    app.advanceTime()
    #expect(app.pitch.noteName == "A4")
    time = 1.1
    app.advanceTime()
    #expect(app.pitch.noteName == "—")
    #expect(app.pitch.isFaded)
    #expect(app.pitch.position == position)
    input.send(frequency: 659.255, amplitude: 0.1)
    #expect(app.pitch.noteName == "E5")
    #expect(!app.pitch.isFaded)
    time = 1.5
    input.send(frequency: 0, amplitude: 0.1)
    time = 1.7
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
    time = 1.09
    app.advanceTime()
    #expect(app.pitch.noteName == "A4")
    input.send(frequency: 659.255, amplitude: 0.1)
    #expect(app.pitch.noteName == "E5")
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
