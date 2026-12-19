import AVFoundation
import Foundation
import Testing

@testable import HibikiCore

@MainActor
struct KeyboardTests {
  @Test func stoppingPreservesPianoTimbre() throws {
    let output = try PianoAudioOutput(offline: true)
    let app = AppController(keyboardOutput: output)
    app.setActive(true)
    app.select(.keyboard)
    app.keyboard.press(60, touch: 1)
    _ = try output.render(seconds: 0.2)
    app.select(.pitchMonitor)
    app.select(.keyboard)
    app.keyboard.press(60, touch: 2)
    let samples = try output.render(seconds: 2)
    let attackEnergy = samples.prefix(4800).reduce(0.0) { $0 + Double($1 * $1) }
    let tailEnergy = samples.suffix(4800).reduce(0.0) { $0 + Double($1 * $1) }
    #expect(tailEnergy < attackEnergy * 0.25, "Piano decay must survive a tool switch")
  }

  enum SystemStop: CaseIterable { case whileRunning, thenAppStops, whileAppPaused }

  @Test(arguments: SystemStop.allCases)
  func systemStopRestoresPianoBeforeConfigurationNotification(_ stop: SystemStop) throws {
    let output = try PianoAudioOutput(offline: true)
    let app = AppController(keyboardOutput: output)
    app.setActive(true)
    app.select(.keyboard)
    if stop == .whileAppPaused { app.select(.pitchMonitor) }
    output.stopAsSystem()
    switch stop {
    case .whileRunning: break
    case .thenAppStops:
      app.setActive(false)
      app.setActive(true)
    case .whileAppPaused: app.select(.keyboard)
    }
    app.keyboard.press(69, touch: 1)
    let samples = try output.render(seconds: 0.35)
    let measured = frequency(samples: Array(samples.suffix(12000)), expected: 440)
    let cents = 1200 * log2(measured / 440)
    let fundamental = magnitude(samples, at: measured)
    let overtone = (2...6).reduce(0.0) { $0 + magnitude(samples, at: Double($1) * measured) }
    print(
      "Piano A4 after system stop: \(measured)Hz (\(cents)c), overtones/f \(overtone / fundamental)"
    )
    #expect(abs(cents) <= 2, "A4 after system stop: \(measured)Hz")
    // The sampler's fallback is a pure sine without overtones.
    #expect(overtone > fundamental * 0.01, "A4 after system stop lost its piano overtones")
  }

  @Test func keyboardRangeAndScrollBelongToTheSession() {
    let app = AppController()
    #expect(app.keyboard.keys.count == 60)
    #expect(app.keyboard.keys.first?.midi == 36)
    #expect(app.keyboard.keys.first?.label == "C2")
    #expect(app.keyboard.keys.last?.midi == 95)
    #expect(app.keyboard.keys.last?.label == "B6")
    #expect(app.keyboard.scrollPosition == 0.5)
    app.keyboard.scroll(to: 1)
    app.select(.keyboard)
    app.setActive(true)
    app.setActive(false)
    app.select(.pitchMonitor)
    app.select(.keyboard)
    #expect(app.keyboard.scrollPosition == 1)
    #expect(AppController().keyboard.scrollPosition == 0.5)
  }
  @Test func pianoTouchesSoundAndReleaseIndependently() throws {
    let output = try PianoAudioOutput(offline: true)
    let app = AppController(keyboardOutput: output)
    app.select(.keyboard)
    app.setActive(true)
    app.keyboard.press(69, touch: 1)
    #expect(app.keyboard.pressedNotes == [69])
    #expect(try output.render(seconds: 0.2).contains { abs($0) > 0.001 })
    app.keyboard.press(72, touch: 2)
    app.keyboard.release(touch: 1)
    #expect(app.keyboard.pressedNotes == [72])
    #expect(try output.render(seconds: 0.3).contains { abs($0) > 0.001 })
    app.keyboard.release(touch: 2)
    let release = try output.render(seconds: 1)
    #expect(release.prefix(1000).contains { abs($0) > 0.00001 })
    #expect(release.suffix(1000).allSatisfy { abs($0) < 0.00001 })
  }

  @Test func interruptionsClearEveryVoiceAndRequireNewTouches() throws {
    let output = try PianoAudioOutput(offline: true)
    let input = PitchAudioInput(source: .pcm)
    let app = AppController(pitchInput: input, keyboardOutput: output)
    app.setActive(true)
    app.select(.keyboard)
    for event in 0..<4 {
      app.keyboard.press(36, touch: 1)
      app.keyboard.press(95, touch: 2)
      _ = try output.render(seconds: 0.1)
      switch event {
      case 0: app.select(.pitchMonitor)
      case 1: app.setActive(false)
      case 2: app.interruptionBegan()
      default: app.audioRouteChanged()
      }
      #expect(app.keyboard.pressedNotes.isEmpty)
      #expect(try output.render(seconds: 0.1).allSatisfy { abs($0) < 0.00001 })
      app.select(.keyboard)
      app.setActive(true)
      app.interruptionEnded()
      app.keyboard.release(touch: 1)
      app.keyboard.release(touch: 2)
      #expect(try output.render(seconds: 0.1).allSatisfy { abs($0) < 0.00001 })
      app.keyboard.press(69, touch: 3)
      #expect(try output.render(seconds: 0.1).contains { abs($0) > 0.001 })
      app.keyboard.release(touch: 3)
    }
  }

  @Test func overlappingSameNoteAndRepeatedTouchesRemainIndependent() throws {
    let output = try PianoAudioOutput(offline: true)
    let app = AppController(keyboardOutput: output)
    app.setActive(true)
    app.select(.keyboard)
    app.keyboard.press(69, touch: 1)
    app.keyboard.press(69, touch: 2)
    app.keyboard.release(touch: 1)
    #expect(app.keyboard.pressedNotes == [69])
    #expect(try output.render(seconds: 0.5).suffix(4800).contains { abs($0) > 0.001 })
    app.keyboard.release(touch: 2)
    _ = try output.render(seconds: 1)
    for _ in 0..<20 {
      app.keyboard.press(36, touch: 1)
      app.keyboard.press(36, touch: 1)
      app.keyboard.release(touch: 1)
    }
    #expect(app.keyboard.pressedNotes.isEmpty)
    #expect(try output.render(seconds: 1).suffix(4800).allSatisfy { abs($0) < 0.00001 })
  }

  @Test func bundledPianoSoundsAtEverySupportedPitch() throws {
    let output = try PianoAudioOutput(offline: true)
    let app = AppController(keyboardOutput: output)
    app.select(.keyboard)
    app.setActive(true)
    var worst = 0.0
    for midi in 36...95 {
      app.audioRouteChanged()
      app.keyboard.press(midi, touch: 1)
      let samples = try output.render(seconds: 0.35)
      #expect(samples.contains { abs($0) > 0.001 }, "Silent MIDI \(midi)")
      let expected = 440 * pow(2, Double(midi - 69) / 12)
      #expect(magnitude(samples, at: expected) > 0.0001, "Missing fundamental for MIDI \(midi)")
      let measured = frequency(samples: Array(samples.suffix(12000)), expected: expected)
      let cents = 1200 * log2(measured / expected)
      worst = max(worst, abs(cents))
      #expect(abs(cents) < 25, "MIDI \(midi): \(measured)Hz, \(cents)c")
      if midi == 69 {
        print("Piano A4: \(measured)Hz (\(cents)c)")
        #expect(abs(cents) <= 2, "A4: \(measured)Hz, \(cents)c")
      }
      app.keyboard.release(touch: 1)
    }
    print("Piano sweep C2–B6: maximum tuning deviation \(worst)c")
  }

  @Test func chordContainsBothTonesAndPitchToolRecovers() throws {
    let output = try PianoAudioOutput(offline: true)
    let input = PitchAudioInput(source: .pcm)
    let app = AppController(pitchInput: input, keyboardOutput: output)
    app.setActive(true)
    #expect(app.pitch.isRunning)
    app.select(.keyboard)
    #expect(!app.pitch.isRunning)
    app.keyboard.press(69, touch: 1)
    app.keyboard.press(76, touch: 2)
    let chord = try output.render(seconds: 0.3)
    #expect(magnitude(chord, at: 440) > 0.001)
    #expect(magnitude(chord, at: 659.255) > 0.001)
    app.keyboard.release(touch: 1)
    let remaining = try output.render(seconds: 0.8)
    let tail = Array(remaining.suffix(9600))
    #expect(magnitude(tail, at: 440) < 0.0001)
    #expect(magnitude(tail, at: 659.255) > 0.001)
    app.select(.pitchMonitor)
    #expect(app.pitch.isRunning)
    #expect(try output.render(seconds: 0.1).allSatisfy { abs($0) < 0.00001 })
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1))
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 512))
    buffer.frameLength = 512
    let data = try #require(buffer.floatChannelData)
    for frame in stride(from: 0, to: 24000, by: 512) {
      for index in 0..<512 {
        data[0][index] = Float(0.2 * sin(2 * .pi * 440 * Double(frame + index) / 48000))
      }
      input.receivePCM(buffer)
    }
    #expect(app.pitch.noteName == "A4")
  }

  private func magnitude(_ samples: [Float], at frequency: Double) -> Double {
    var real = 0.0
    var imaginary = 0.0
    for (index, sample) in samples.enumerated() {
      let phase = 2 * Double.pi * frequency * Double(index) / 48000
      let window = 0.5 - 0.5 * cos(2 * Double.pi * Double(index) / Double(samples.count - 1))
      real += Double(sample) * window * cos(phase)
      imaginary += Double(sample) * window * sin(phase)
    }
    return 4 * hypot(real, imaginary) / Double(samples.count)
  }

  private func frequency(samples: [Float], expected: Double) -> Double {
    let period = 48000 / expected
    let lower = max(2, Int(period * 0.95))
    let upper = Int(ceil(period * 1.05))
    func score(_ lag: Int) -> Double {
      var cross = 0.0
      var energy = 0.0
      var delayed = 0.0
      for index in upper + 1..<samples.count {
        let left = Double(samples[index])
        let right = Double(samples[index - lag])
        cross += left * right
        energy += left * left
        delayed += right * right
      }
      return cross / max(1e-20, sqrt(energy * delayed))
    }
    let best = (lower...upper).max { score($0) < score($1) }!
    let left = score(best - 1)
    let center = score(best)
    let right = score(best + 1)
    let offset = 0.5 * (left - right) / (left - 2 * center + right)
    return 48000 / (Double(best) + offset)
  }

}
