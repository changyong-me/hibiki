import AVFoundation
import Foundation
import Synchronization
import Testing

@testable import HibikiCore

@MainActor
struct AudioResponsivenessTests {
  @Test func slowMicrophoneDoesNotBlockTabSelection() async throws {
    let hardware = RecordingAudioHardware()
    let session = AudioSession(hardware: hardware)
    let microphone = SlowMicrophone()
    let input = PitchAudioInput(audioSession: session, microphone: microphone)
    let app = AppController(pitchInput: input)
    app.select(.keyboard)
    app.setActive(true)
    let start = ContinuousClock.now
    app.select(.pitchMonitor)
    let elapsed = start.duration(to: .now)
    #expect(elapsed < .milliseconds(50), "Tuner selection blocked the main actor: \(elapsed)")
    await session.work.drain()
    #expect(microphone.starts == 1)
    #expect(!microphone.startedOnMain)
    app.setActive(false)
    await session.work.drain()
    #expect(hardware.activeTool == nil)
  }

  @Test func leavingDuringStartupStopsMicrophoneBeforeTheNextToolStarts() async throws {
    let hardware = RecordingAudioHardware()
    let session = AudioSession(hardware: hardware)
    let microphone = GatedMicrophone()
    let app = AppController(
      pitchInput: PitchAudioInput(audioSession: session, microphone: microphone))
    app.setActive(true)
    try await waitUntil { microphone.starts == 1 }
    let commands = AudioOutputCommands(offline: false, audioSession: session)
    let owner = NSObject()
    let ownerID = ObjectIdentifier(owner)
    let work = session.work
    let began = ContinuousClock.now
    app.select(.keyboard)
    try commands.run {
      #expect(!microphone.running, "Microphone must stop before playback takes the session")
      try work.start(for: ownerID, tool: .keyboard, audio: {}, rollback: {})
    }
    #expect(began.duration(to: .now) < .milliseconds(50))
    microphone.allowStart()
    await session.work.drain()
    #expect(!microphone.running)
    #expect(hardware.activeTool == .keyboard)
    #expect(!app.pitch.isRunning)
    commands.stop { work.stop(for: ownerID) }
    await work.drain()
    #expect(hardware.activeTool == nil)
  }

  @Test func rapidReturnsSkipCancelledStartsAndDiscardOldPCM() async throws {
    let hardware = RecordingAudioHardware()
    let session = AudioSession(hardware: hardware)
    let microphone = GatedMicrophone()
    let input = PitchAudioInput(audioSession: session, microphone: microphone)
    let app = AppController(pitchInput: input)
    app.setActive(true)
    try await waitUntil { microphone.starts == 1 }
    app.select(.keyboard)
    app.select(.pitchMonitor)
    app.select(.metronome)
    app.select(.pitchMonitor)
    microphone.allowStart()
    await session.work.drain()
    #expect(microphone.starts == 2)
    #expect(microphone.running)
    #expect(hardware.activeTool == .pitchMonitor)
    await microphone.sendTone(to: 0)
    try await Task.sleep(for: .milliseconds(20))
    #expect(app.pitch.noteName == "—")
    await microphone.sendTone(to: 1)
    try await waitUntil { app.pitch.noteName == "A4" }
    app.setActive(false)
    await session.work.drain()
    #expect(!microphone.running)
    #expect(hardware.activeTool == nil)
  }

  @Test func obsoleteStartFailureDoesNotStopTheLatestRequest() async throws {
    let session = AudioSession(hardware: RecordingAudioHardware())
    let microphone = GatedMicrophone(failFirstStart: true)
    let app = AppController(
      pitchInput: PitchAudioInput(audioSession: session, microphone: microphone))
    app.setActive(true)
    try await waitUntil { microphone.starts == 1 }
    app.select(.keyboard)
    app.select(.pitchMonitor)
    microphone.allowStart()
    await session.work.drain()
    try await Task.sleep(for: .milliseconds(20))
    #expect(app.pitch.errorMessage == nil)
    #expect(app.pitch.isRunning)
    #expect(microphone.running)
    app.setActive(false)
    await session.work.drain()
  }

  @Test func asynchronousActivationFailureIsShownAndCanRetry() async throws {
    let hardware = RecordingAudioHardware(failActivation: true)
    let session = AudioSession(hardware: hardware)
    let microphone = SlowMicrophone()
    let app = AppController(
      pitchInput: PitchAudioInput(audioSession: session, microphone: microphone))
    app.setActive(true)
    try await waitUntil { app.pitch.errorMessage != nil }
    await session.work.drain()
    #expect(!app.pitch.isRunning)
    #expect(hardware.activeTool == nil)
    hardware.failActivation = false
    app.select(.keyboard)
    app.select(.pitchMonitor)
    await session.work.drain()
    #expect(app.pitch.errorMessage == nil)
    #expect(app.pitch.isRunning)
    #expect(hardware.activeTool == .pitchMonitor)
    app.setActive(false)
    await session.work.drain()
  }

  @Test(arguments: [Tool.keyboard, .metronome])
  func asynchronousPlaybackFailureClearsTheDisplay(tool: Tool) async throws {
    let hardware = RecordingAudioHardware(failActivation: true)
    let session = AudioSession(hardware: hardware)
    let piano = try PianoAudioOutput(audioSession: session)
    let metronome = try MetronomeAudioOutput(audioSession: session)
    let app = AppController(keyboardOutput: piano, metronomeOutput: metronome)
    app.select(tool)
    app.setActive(true)
    if tool == .keyboard {
      app.keyboard.press(69, touch: 1)
      try await waitUntil { app.keyboard.errorMessage != nil }
      #expect(app.keyboard.pressedNotes.isEmpty)
    } else {
      app.metronome.start()
      try await waitUntil { app.metronome.errorMessage != nil }
      #expect(!app.metronome.isPlaying)
      #expect(app.metronome.position == nil)
    }
    await session.work.drain()
    #expect(hardware.activeTool == nil)
    app.setActive(false)
    await session.work.drain()
  }

  @Test func firstKeyAfterTunerDoesNotWaitForSessionDeactivation() async throws {
    let hardware = RecordingAudioHardware(deactivationDelay: 0.15)
    let session = AudioSession(hardware: hardware)
    let microphone = SlowMicrophone()
    let piano = try PianoAudioOutput(offline: true, audioSession: session)
    let app = AppController(
      pitchInput: PitchAudioInput(audioSession: session, microphone: microphone),
      keyboardOutput: piano, audioSession: session)
    app.setActive(true)
    await session.work.drain()
    let began = ContinuousClock.now
    app.select(.keyboard)
    app.keyboard.press(69, touch: 1)
    let elapsed = began.duration(to: .now)
    #expect(elapsed < .milliseconds(100), "First key waited for session teardown: \(elapsed)")
    #expect(try piano.render(seconds: 0.1).contains { abs($0) > 0.001 })
    #expect(hardware.activeTool == .keyboard)
    #expect(hardware.deactivations == 0)
    app.setActive(false)
    await session.work.drain()
    #expect(hardware.activeTool == nil)
    #expect(hardware.deactivations == 1)
  }

  @Test func idleMetronomeKeepsPlaybackReadyWithoutPlaying() async throws {
    let hardware = RecordingAudioHardware()
    let session = AudioSession(hardware: hardware)
    let metronome = try MetronomeAudioOutput(offline: true, audioSession: session)
    let app = AppController(
      pitchInput: PitchAudioInput(audioSession: session, microphone: SlowMicrophone()),
      metronomeOutput: metronome, audioSession: session)
    app.setActive(true)
    await session.work.drain()
    app.select(.metronome)
    await session.work.drain()
    #expect(hardware.activeTool == .metronome)
    #expect(hardware.deactivations == 0)
    #expect(!app.pitch.isRunning)
    #expect(!app.metronome.isPlaying)
    #expect(try metronome.render(seconds: 0.1).allSatisfy { abs($0) < 0.0001 })
    app.setActive(false)
    await session.work.drain()
    #expect(hardware.activeTool == nil)
    #expect(hardware.deactivations == 1)
  }

  @Test func failedHandoffReleasesTheSessionAndKeyboardCanRetry() async throws {
    let hardware = RecordingAudioHardware()
    let session = AudioSession(hardware: hardware)
    let piano = try PianoAudioOutput(offline: true, audioSession: session)
    let app = AppController(
      pitchInput: PitchAudioInput(audioSession: session, microphone: SlowMicrophone()),
      keyboardOutput: piano, audioSession: session)
    app.setActive(true)
    await session.work.drain()
    hardware.failActivation = true
    app.select(.keyboard)
    await session.work.drain()
    #expect(app.keyboard.errorMessage != nil)
    #expect(hardware.activeTool == nil)
    #expect(hardware.deactivations == 1)
    hardware.failActivation = false
    app.keyboard.press(69, touch: 1)
    #expect(app.keyboard.errorMessage == nil)
    #expect(try piano.render(seconds: 0.1).contains { abs($0) > 0.001 })
    app.interruptionBegan()
    await session.work.drain()
    #expect(hardware.activeTool == nil)
    #expect(app.keyboard.pressedNotes.isEmpty)
  }

  private func waitUntil(_ condition: () -> Bool) async throws {
    let deadline = ContinuousClock.now + .seconds(10)
    while !condition(), ContinuousClock.now < deadline {
      try await Task.sleep(for: .milliseconds(5))
    }
    try #require(condition())
  }
}

private final class RecordingAudioHardware: AudioSessionHardware, Sendable {
  private struct State {
    var activeTool: Tool?
    var failActivation = false
    var deactivations = 0
  }
  private let state: Mutex<State>
  private let deactivationDelay: TimeInterval
  init(failActivation: Bool = false, deactivationDelay: TimeInterval = 0) {
    state = Mutex(State(failActivation: failActivation))
    self.deactivationDelay = deactivationDelay
  }
  var activeTool: Tool? { state.withLock { $0.activeTool } }
  var deactivations: Int { state.withLock { $0.deactivations } }
  var failActivation: Bool {
    get { state.withLock { $0.failActivation } }
    set { state.withLock { $0.failActivation = newValue } }
  }
  func activate(for tool: Tool) throws {
    try state.withLock {
      $0.activeTool = tool
      if $0.failActivation { throw CocoaError(.fileReadUnknown) }
    }
  }
  func deactivate() {
    if activeTool == .pitchMonitor { Thread.sleep(forTimeInterval: deactivationDelay) }
    state.withLock {
      $0.activeTool = nil
      $0.deactivations += 1
    }
  }
}

private final class SlowMicrophone: MicrophoneCapture, Sendable {
  let permission = MicrophonePermission.granted
  private let state = Mutex((starts: 0, startedOnMain: false))
  var starts: Int { state.withLock { $0.starts } }
  var startedOnMain: Bool { state.withLock { $0.startedOnMain } }
  func start(tap: @escaping @Sendable (AVAudioPCMBuffer, AVAudioTime) -> Void) throws {
    state.withLock {
      $0.starts += 1
      $0.startedOnMain = Thread.isMainThread
    }
    Thread.sleep(forTimeInterval: 0.15)
  }
  func stop() {}
}

private final class GatedMicrophone: MicrophoneCapture, Sendable {
  let permission = MicrophonePermission.granted
  private struct State {
    var running = false
    var taps: [@Sendable (AVAudioPCMBuffer, AVAudioTime) -> Void] = []
  }
  private let state = Mutex(State())
  private let gate = DispatchSemaphore(value: 0)
  private let failFirstStart: Bool
  init(failFirstStart: Bool = false) { self.failFirstStart = failFirstStart }
  var starts: Int { state.withLock { $0.taps.count } }
  var running: Bool { state.withLock { $0.running } }
  func allowStart() { gate.signal() }
  func start(tap: @escaping @Sendable (AVAudioPCMBuffer, AVAudioTime) -> Void) throws {
    let first = state.withLock {
      $0.taps.append(tap)
      return $0.taps.count == 1
    }
    if first {
      #expect(gate.wait(timeout: .now() + 30) == .success)
      if failFirstStart { throw CocoaError(.fileReadUnknown) }
    }
    state.withLock { $0.running = true }
  }
  func stop() { state.withLock { $0.running = false } }

  func sendTone(to index: Int) async {
    let tap = state.withLock { $0.taps[index] }
    await Task.detached {
      let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1)!
      let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 512)!
      buffer.frameLength = 512
      for frame in stride(from: 0, to: 16_384, by: 512) {
        for sample in 0..<512 {
          buffer.floatChannelData![0][sample] = Float(
            0.2 * sin(2 * Double.pi * 440 * Double(frame + sample) / 48_000))
        }
        tap(buffer, AVAudioTime(sampleTime: Int64(frame), atRate: 48_000))
      }
    }.value
  }
}
