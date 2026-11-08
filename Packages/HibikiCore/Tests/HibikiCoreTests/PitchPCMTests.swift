import AVFoundation
import Foundation
import Testing

@testable import HibikiCore

@MainActor
@Suite(.serialized)
struct PitchPCMTests {
  /// Display latency is checked in audio time. Wall-clock analysis cost is checked as a share
  /// of the audio it covers, so one preempted callback on a busy machine does not fail a test.
  private let realTimeBudget = 0.5

  @Test(arguments: [44_100.0, 48_000.0])
  func continuousGlideProducesEvenPositionSteps(rate: Double) throws {
    for direction in [-1.0, 1.0] {
      let input = PitchAudioInput(source: .pcm)
      let app = AppController(pitchInput: input)
      app.setActive(true)
      defer { app.setActive(false) }
      let format = try #require(AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1))
      let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 512))
      buffer.frameLength = 512
      let data = try #require(buffer.floatChannelData)[0]
      var phase = 0.0
      var steps: [Double] = []
      for block in 0..<200 {
        for sample in 0..<512 {
          let time = Double(block * 512 + sample) / rate
          let frequency = 440 * pow(2, direction * 7.5 * time / 12)
          phase += 2 * Double.pi * frequency / rate
          data[sample] = Float(0.2 * sin(phase))
        }
        let previous = app.pitch.position
        input.receivePCM(buffer)
        if block > 40 { steps.append(direction * (app.pitch.position - previous)) }
      }
      let expected = 7.5 * 512 / rate
      let smallest = try #require(steps.min())
      let largest = try #require(steps.max())
      print("PCM glide \(rate)Hz: steps=\(smallest)...\(largest), expected=\(expected)")
      // Allow isolated estimator noise, but reject a recurring slow/fast cadence.
      let uneven = steps.filter { $0 < expected * 0.75 || $0 > expected * 1.25 }.count
      #expect(uneven <= steps.count / 20)
      #expect(largest < expected * 1.5)
    }
  }

  @Test func microphoneCallbackDeliversPitchFromAudioQueue() async throws {
    let input = PitchAudioInput(source: .pcm)
    let app = AppController(pitchInput: input)
    app.setActive(true)
    let callback = input.makeMicrophoneTap()
    try await Task.detached {
      let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
      let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 512))
      buffer.frameLength = 512
      let data = try #require(buffer.floatChannelData)[0]
      for frame in stride(from: 0, to: 16_384, by: 512) {
        for index in 0..<512 {
          data[index] = Float(0.2 * sin(2 * Double.pi * 440 * Double(frame + index) / 48_000))
        }
        callback(buffer, AVAudioTime(sampleTime: Int64(frame), atRate: 48_000))
      }
    }.value
    let deadline = ContinuousClock.now + .seconds(2)
    while app.pitch.noteName != "A4", ContinuousClock.now < deadline {
      try await Task.sleep(for: .milliseconds(10))
    }
    #expect(app.pitch.noteName == "A4")
    #expect(abs(app.pitch.cents) <= 5)
    app.setActive(false)
  }

  @Test func knownPCMReachesDisplayAcrossRange() throws {
    for rate in [44_100.0, 48_000.0] {
      for (frequency, name) in [
        (30.8677, "B0"), (41.2034, "E1"), (110.0, "A2"),
        (440.0, "A4"), (659.2551, "E5"), (2093.0045, "C7"),
      ] {
        let input = PitchAudioInput(source: .pcm)
        var time = 0.0
        let app = AppController(pitchInput: input, now: { time })
        app.setActive(true)
        var first: Double?
        var frame = 0
        while time < 0.5 {
          let buffer = try tone(frequency: frequency, rate: rate, frame: frame)
          frame += Int(buffer.frameLength)
          time = Double(frame) / rate
          input.receivePCM(buffer)
          if app.pitch.noteName == name, abs(app.pitch.cents) <= 5, first == nil { first = time }
        }
        print("PCM \(rate)Hz \(name): first=\(first ?? -1)s cents=\(app.pitch.cents)")
        #expect(first != nil && first! <= 0.2)
        #expect(app.pitch.noteName == name)
        #expect(abs(app.pitch.cents) <= 5)
        app.setActive(false)
      }
    }
  }

  // Keep the 168 ms measurement budget separate from the ruler animation tests.
  @Test func everySemitoneAndDetuningUpdateWithinTarget() throws {
    var worstLatency = 0.0
    var worstError = 0.0
    var worstProcessing = 0.0
    var totalProcessing = 0.0
    var totalAudio = 0.0
    for rate in [44_100.0, 48_000.0] {
      let input = PitchAudioInput(source: .pcm)
      var time = 0.0
      let app = AppController(pitchInput: input, now: { time })
      app.setActive(true)
      for midi in 23...96 {
        // Alternate +20 and -20 cents. Include the exact endpoints.
        let detuning = midi == 23 || midi == 96 ? 0.0 : (midi.isMultiple(of: 2) ? 20.0 : -20.0)
        let frequency = 440 * pow(2, (Double(midi) - 69 + detuning / 100) / 12)
        var first: Double?
        var frame = 0
        while Double(frame) / rate < 0.3 {
          let buffer = try tone(frequency: frequency, rate: rate, frame: frame)
          frame += Int(buffer.frameLength)
          time += Double(buffer.frameLength) / rate
          let began = ProcessInfo.processInfo.systemUptime
          input.receivePCM(buffer)
          let processing = ProcessInfo.processInfo.systemUptime - began
          worstProcessing = max(worstProcessing, processing)
          totalProcessing += processing
          totalAudio += Double(buffer.frameLength) / rate
          let error = abs(1200 * log2(max(app.pitch.frequency, 1) / frequency))
          if !app.pitch.isFaded, error <= 5, first == nil {
            first = Double(frame) / rate
          }
          if Double(frame) / rate >= 0.25 { worstError = max(worstError, error) }
        }
        #expect(first != nil && first! <= 0.168, "MIDI \(midi) at \(rate): \(first ?? -1)")
        #expect(abs(1200 * log2(max(app.pitch.frequency, 1) / frequency)) <= 5)
        worstLatency = max(worstLatency, first ?? 1)
      }
      app.setActive(false)
    }
    let load = totalProcessing / totalAudio
    print(
      "Sweep: worst measurement update=\(worstLatency)s, error=\(worstError)c, callback=\(worstProcessing)s, load=\(load)"
    )
    #expect(load <= realTimeBudget, "Analysis took \(load) of real time")
  }

  @Test func largePitchChangesAndHarmonicBassMeetTarget() throws {
    var totalCost = 0.0
    var totalAudio = 0.0
    for rate in [44_100.0, 48_000.0] {
      let input = PitchAudioInput(source: .pcm)
      var time = 0.0
      let app = AppController(pitchInput: input, now: { time })
      app.setActive(true)
      for frequency in [440.0, 30.8677, 2093.0045, 41.2034, 55.0, 73.4162, 98.0, 659.2551] {
        var first: Double?
        for frame in stride(from: 0, to: Int(rate * 0.4), by: 512) {
          let buffer = try tone(frequency: frequency, rate: rate, frame: frame, harmonics: true)
          time += 512 / rate
          let began = ProcessInfo.processInfo.systemUptime
          input.receivePCM(buffer)
          totalCost += ProcessInfo.processInfo.systemUptime - began
          totalAudio += 512 / rate
          let error = abs(1200 * log2(max(app.pitch.frequency, 1) / frequency))
          if !app.pitch.isFaded, error <= 5, first == nil {
            first = Double(frame + 512) / rate
          }
        }
        print("Harmonics \(rate)Hz \(frequency)Hz first=\(first ?? -1)")
        #expect(first != nil && first! <= 0.168)
        #expect(abs(1200 * log2(max(app.pitch.frequency, 1) / frequency)) <= 5)
      }
    }
    let load = totalCost / totalAudio
    print("Harmonics: load=\(load)")
    #expect(load <= realTimeBudget, "Analysis took \(load) of real time")
  }

  @Test func pcmNoiseAndSilenceExpireAndFormatChangesRecover() throws {
    let input = PitchAudioInput(source: .pcm)
    var time = 0.0
    let app = AppController(pitchInput: input, now: { time })
    app.setActive(true)
    for frame in stride(from: 0, to: 16000, by: 512) {
      time += 512 / 48000
      input.receivePCM(try tone(frequency: 440, rate: 48000, frame: frame))
    }
    #expect(app.pitch.noteName == "A4")
    let silence = try tone(frequency: 0, rate: 48000, frame: 0)
    input.receivePCM(silence)
    time += 0.999
    app.advanceTime()
    #expect(app.pitch.noteName == "A4")
    time += 0.0011
    app.advanceTime()
    #expect(app.pitch.noteName == "—")
    var random: UInt64 = 12345
    for frame in stride(from: 0, to: 48000, by: 512) {
      let noise = try tone(frequency: 0, rate: 48000, frame: frame)
      let data = try #require(noise.floatChannelData)
      for index in 0..<512 {
        random = random &* 6_364_136_223_846_793_005 &+ 1
        data[0][index] = Float(Double(random >> 32) / Double(UInt32.max) - 0.5)
      }
      time += 512 / 48000
      input.receivePCM(noise)
    }
    #expect(app.pitch.noteName == "—")
    app.audioRouteChanged()
    for frame in stride(from: 0, to: 16000, by: 512) {
      time += 512 / 44100
      input.receivePCM(try tone(frequency: 659.2551, rate: 44100, frame: frame))
    }
    #expect(app.pitch.noteName == "E5")
    #expect(abs(app.pitch.cents) <= 5)
    #expect(input.sampleRate == 44100)
  }

  private func tone(frequency: Double, rate: Double, frame: Int, harmonics: Bool = false) throws
    -> AVAudioPCMBuffer
  {
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1))
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 512))
    buffer.frameLength = 512
    let data = try #require(buffer.floatChannelData)
    for index in 0..<512 {
      let phase = 2 * Double.pi * frequency * Double(frame + index) / rate
      let harmonic = harmonics ? 0.1 * sin(2 * phase) + 0.05 * sin(3 * phase) : 0
      data[0][index] = Float(0.2 * sin(phase) + harmonic)
    }
    return buffer
  }
}
