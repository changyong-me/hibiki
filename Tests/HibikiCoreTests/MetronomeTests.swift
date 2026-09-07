import HibikiCore
import Testing

@MainActor
struct MetronomeTests {
  @Test func tempoInputKeepsOnlyValidSessionValues() {
    let app = AppController()
    #expect(app.metronome.bpm == 120)
    #expect(app.metronome.meter == .fourFour)
    #expect(!app.metronome.isPlaying)
    for invalid in ["39", "201", "abc", "120.5", ""] {
      #expect(!app.setMetronomeBPM(invalid))
      #expect(app.metronome.bpm == 120)
    }
    #expect(app.setMetronomeBPM("40"))
    app.adjustMetronomeBPM(by: -1)
    #expect(app.metronome.bpm == 40)
    app.adjustMetronomeBPM(by: 1)
    #expect(app.metronome.bpm == 41)
    #expect(app.setMetronomeBPM("200"))
    app.adjustMetronomeBPM(by: 1)
    #expect(app.metronome.bpm == 200)
  }
  @Test(arguments: Meter.allCases) func clicksAndPositionsUseTheAudioClock(meter: Meter) throws {
    let output = try MetronomeAudioOutput(offline: true)
    let app = AppController(metronomeOutput: output)
    app.select(.metronome)
    app.setActive(true)
    app.setMetronomeMeter(meter)
    app.startMetronome()
    #expect(app.metronome.position == 0)
    let audio = try output.render(seconds: 2.1)
    #expect(onsets(audio) == [1, 24001, 48001, 72001, 96001])
    let cycle = meter == .sixEight ? 2 : meter.positions
    #expect(crossings(Array(audio[0..<960])) > crossings(Array(audio[24000..<24960])))
    #expect(
      crossings(Array(audio[cycle * 24000..<cycle * 24000 + 960]))
        == crossings(Array(audio[0..<960])))
    app.stopMetronome()
    #expect(app.metronome.position == nil)
    #expect(try output.render(seconds: 2).allSatisfy { abs($0) < 0.00001 })
    app.setMetronomeMeter(.sixEight)
    app.startMetronome()
    for position in 0..<6 {
      app.advanceTime()
      #expect(app.metronome.position == position)
      _ = try output.render(seconds: 1.0 / 6)
    }
    app.advanceTime()
    #expect(app.metronome.position == 0)
  }

  @Test func tempoChangesAtNextBeatAndMeterRestartsWithoutExtraClicks() throws {
    let output = try MetronomeAudioOutput(offline: true)
    let app = AppController(metronomeOutput: output)
    app.select(.metronome)
    app.setActive(true)
    app.startMetronome()
    var audio = try output.render(seconds: 0.2)
    #expect(app.setMetronomeBPM("200"))
    audio += try output.render(seconds: 1.3)
    #expect(onsets(audio) == [1, 24001, 38401, 52801, 67201])
    app.setMetronomeMeter(.threeFour)
    #expect(app.metronome.position == 0)
    #expect(onsets(try output.render(seconds: 1)) == [1, 14401, 28801, 43201])
    for _ in 0..<10 {
      app.stopMetronome()
      app.startMetronome()
      app.startMetronome()
      app.setMetronomeMeter(.sixEight)
      app.setMetronomeMeter(.twoFour)
    }
    #expect(onsets(try output.render(seconds: 1)) == [1, 14401, 28801, 43201])
  }

  @Test func longPlaybackDoesNotLoseClicksAtBufferBoundaries() throws {
    let output = try MetronomeAudioOutput(offline: true)
    let app = AppController(metronomeOutput: output)
    app.select(.metronome)
    app.setActive(true)
    #expect(app.setMetronomeBPM("200"))
    app.startMetronome()
    let clicks = onsets(try output.render(seconds: 10))
    #expect(clicks.count == 34)
    #expect(zip(clicks, clicks.dropFirst()).allSatisfy { $1 - $0 == 14400 })
  }

  @Test func lifecycleClearsAudioAndPreservesSettingsAcrossRealTools() throws {
    let output = try MetronomeAudioOutput(offline: true)
    let piano = try PianoAudioOutput(offline: true)
    let input = PitchAudioInput(source: .pcm)
    let app = AppController(pitchInput: input, keyboardOutput: piano, metronomeOutput: output)
    app.setActive(true)
    #expect(app.pitch.isRunning)
    app.select(.metronome)
    #expect(!app.pitch.isRunning)
    #expect(app.setMetronomeBPM("40"))
    app.setMetronomeMeter(.sixEight)
    for event in 0..<4 {
      app.startMetronome()
      #expect(onsets(try output.render(seconds: 1.6)) == [1, 72001])
      switch event {
      case 0: app.select(.keyboard)
      case 1: app.setActive(false)
      case 2: app.interruptionBegan()
      default: app.audioRouteChanged()
      }
      #expect(!app.metronome.isPlaying)
      #expect(try output.render(seconds: 2).allSatisfy { abs($0) < 0.00001 })
      app.select(.metronome)
      app.setActive(true)
      app.interruptionEnded(shouldResume: true)
      #expect(!app.metronome.isPlaying)
      #expect(app.metronome.bpm == 40)
      #expect(app.metronome.meter == .sixEight)
    }
    app.select(.keyboard)
    app.pressKey(69, touch: 1)
    #expect(try piano.render(seconds: 0.1).contains { abs($0) > 0.001 })
    app.select(.metronome)
    #expect(app.keyboard.pressedNotes.isEmpty)
    #expect(try piano.render(seconds: 0.1).allSatisfy { abs($0) < 0.00001 })
    app.startMetronome()
    app.select(.pitchMonitor)
    #expect(app.pitch.isRunning)
    #expect(!app.metronome.isPlaying)
    #expect(AppController().metronome.bpm == 120)
    #expect(AppController().metronome.meter == .fourFour)
  }

  private func onsets(_ samples: [Float]) -> [Int] {
    var result: [Int] = []
    var silent = 48000
    for (index, sample) in samples.enumerated() {
      if abs(sample) > 0.0001 {
        if silent > 960 { result.append(index) }
        silent = 0
      } else {
        silent += 1
      }
    }
    return result
  }

  private func crossings(_ samples: [Float]) -> Int {
    zip(samples, samples.dropFirst()).filter { $0 < 0 && $1 >= 0 }.count
  }
}
