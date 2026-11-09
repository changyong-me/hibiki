import AVFoundation
import Foundation
import Testing

@testable import HibikiCore

@MainActor
struct AudioSessionTests {
  @Test func rejectedPitchStartDoesNotDeliverSamplesOrReleaseAnotherTool() throws {
    let hardware = TestAudioSessionHardware()
    let session = AudioSession(hardware: hardware)
    let piano = NSObject()
    try session.start(for: piano, tool: .keyboard) {
    } rollback: {
    }
    let input = PitchAudioInput(source: .pcm, audioSession: session)
    var delivered = false
    #expect(throws: CocoaError.self) {
      try input.start { _ in delivered = true }
    }
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1))
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1))
    buffer.frameLength = 1
    buffer.floatChannelData![0][0] = 0
    input.receivePCM(buffer)
    #expect(!delivered)
    #expect(hardware.activeTool == .keyboard)
    session.stop(for: piano)
  }

  @Test(arguments: Tool.allCases)
  func partialActivationFailureShowsAnErrorAndEachToolCanRetry(tool: Tool) throws {
    let hardware = TestAudioSessionHardware()
    hardware.failActivation = true
    let session = AudioSession(hardware: hardware)
    let input = PitchAudioInput(source: .pcm, audioSession: session)
    let piano = try PianoAudioOutput(offline: true, audioSession: session)
    let metronome = try MetronomeAudioOutput(offline: true, audioSession: session)
    let app = AppController(pitchInput: input, keyboardOutput: piano, metronomeOutput: metronome)
    app.select(tool)
    app.setActive(true)
    switch tool {
    case .pitchMonitor:
      #expect(app.pitch.errorMessage != nil)
      #expect(!app.pitch.isRunning)
    case .keyboard:
      app.keyboard.press(69, touch: 1)
      #expect(app.keyboard.errorMessage != nil)
      #expect(app.keyboard.pressedNotes.isEmpty)
    case .metronome:
      app.metronome.start()
      #expect(app.metronome.errorMessage != nil)
      #expect(!app.metronome.isPlaying)
    }
    #expect(hardware.activeTool == nil)

    hardware.failActivation = false
    app.setActive(false)
    app.setActive(true)
    switch tool {
    case .pitchMonitor:
      #expect(app.pitch.isRunning)
      #expect(app.pitch.errorMessage == nil)
    case .keyboard:
      app.keyboard.press(69, touch: 1)
      #expect(app.keyboard.errorMessage == nil)
      #expect(try piano.render(seconds: 0.1).contains { abs($0) > 0.001 })
    case .metronome:
      app.metronome.start()
      #expect(app.metronome.errorMessage == nil)
      #expect(try metronome.render(seconds: 0.1).contains { abs($0) > 0.001 })
    }
    #expect(hardware.activeTool == tool)
    app.setActive(false)
    #expect(hardware.activeTool == nil)
  }

  @Test func toolTransitionsShareSessionOwnershipAndKeepRealAudioWorking() async throws {
    let hardware = TestAudioSessionHardware()
    let session = AudioSession(hardware: hardware)
    let input = PitchAudioInput(source: .pcm, audioSession: session)
    let piano = try PianoAudioOutput(offline: true, audioSession: session)
    let metronome = try MetronomeAudioOutput(offline: true, audioSession: session)
    let app = AppController(
      pitchInput: input, keyboardOutput: piano, metronomeOutput: metronome, audioSession: session)
    app.setActive(true)
    #expect(hardware.activeTool == .pitchMonitor)
    app.select(.keyboard)
    await session.work.drain()
    #expect(hardware.activeTool == .keyboard)
    app.keyboard.press(69, touch: 1)
    #expect(hardware.activeTool == .keyboard)
    #expect(try piano.render(seconds: 0.1).contains { abs($0) > 0.001 })
    app.select(.metronome)
    await session.work.drain()
    #expect(hardware.activeTool == .metronome)
    #expect(!app.metronome.isPlaying)
    app.metronome.start()
    #expect(hardware.activeTool == .metronome)
    #expect(try metronome.render(seconds: 0.1).contains { abs($0) > 0.001 })
    app.select(.pitchMonitor)
    await session.work.drain()
    #expect(hardware.activeTool == .pitchMonitor)
    #expect(app.pitch.isRunning)
    app.setActive(false)
    #expect(hardware.activeTool == nil)
  }

  @Test func repeatedNotesReuseTheSessionAndAnotherOwnerCannotTakeIt() throws {
    let hardware = TestAudioSessionHardware()
    let session = AudioSession(hardware: hardware)
    let piano = NSObject()
    let metronome = NSObject()
    try session.start(for: piano, tool: .keyboard) {
    } rollback: {
    }
    try session.start(for: piano, tool: .keyboard) {
    } rollback: {
    }
    #expect(hardware.activations == 1)
    #expect(throws: CocoaError.self) {
      try session.start(for: metronome, tool: .metronome) {
        Issue.record("A second owner must not start audio")
      } rollback: {
      }
    }
    #expect(hardware.activeTool == .keyboard)
    session.stop(for: piano)
    #expect(hardware.activeTool == nil)
  }

  @Test func onlyTheOwnerCanReleaseAnActiveSession() throws {
    let hardware = TestAudioSessionHardware()
    let session = AudioSession(hardware: hardware)
    let pitch = NSObject()
    let piano = NSObject()
    try session.start(for: pitch, tool: .pitchMonitor) {
    } rollback: {
    }
    session.stop(for: piano)
    #expect(hardware.activeTool == .pitchMonitor)
    session.stop(for: pitch)
    try session.start(for: piano, tool: .keyboard) {
    } rollback: {
    }
    session.stop(for: pitch)
    #expect(hardware.activeTool == .keyboard)
    session.stop(for: piano)
    #expect(hardware.activeTool == nil)
  }

  @Test func failedEngineStartReleasesSessionAfterCleaningAudioAndCanRetry() throws {
    let hardware = TestAudioSessionHardware()
    let session = AudioSession(hardware: hardware)
    let owner = NSObject()
    var audioAllocated = false
    hardware.canDeactivate = { !audioAllocated }

    #expect(throws: CocoaError.self) {
      try session.start(for: owner, tool: .keyboard) {
        #expect(hardware.activeTool == .keyboard)
        audioAllocated = true
        throw CocoaError(.fileReadUnknown)
      } rollback: {
        audioAllocated = false
      }
    }
    #expect(!audioAllocated)
    #expect(hardware.activeTool == nil)
    try session.start(for: owner, tool: .keyboard) {
    } rollback: {
    }
    #expect(hardware.activeTool == .keyboard)
    session.stop(for: owner)
    #expect(hardware.activeTool == nil)
  }
}

final class TestAudioSessionHardware: AudioSessionHardware {
  var activeTool: Tool?
  var activations = 0
  var failActivation = false
  var canDeactivate: () -> Bool = { true }

  func activate(for tool: Tool) throws {
    activations += 1
    activeTool = tool
    if failActivation { throw CocoaError(.fileReadUnknown) }
  }

  func deactivate() {
    #expect(canDeactivate(), "Audio must stop before the session is deactivated")
    activeTool = nil
  }
}
