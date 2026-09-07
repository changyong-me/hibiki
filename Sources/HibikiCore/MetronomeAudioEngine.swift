import AVFoundation
import Foundation

/// Engine and scheduler state are confined to the shared audio work queue.
final class MetronomeAudioEngine: @unchecked Sendable {
  private let engine = AVAudioEngine()
  private let player = AVAudioPlayerNode()
  private let offline: Bool
  private let rate = 48000.0
  private let work: AudioWorkQueue
  private var running = false
  private var meter: Meter = .fourFour
  private var bpm = 120
  private var origin: Int64 = 0
  private var renderedOrigin: Int64 = 0
  private var queuedUntil: Int64 = 0
  private struct Beat {
    let frame: Int64
    let index: Int
    let period: Int64
  }
  private var beats: [Beat] = []
  private let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1)!

  init(offline: Bool, work: AudioWorkQueue) throws {
    self.offline = offline
    self.work = work
    engine.attach(player)
    engine.connect(player, to: engine.mainMixerNode, format: format)
    if offline {
      try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
    }
    engine.prepare()
  }

  private var frame: Int64 {
    if offline { return origin + engine.manualRenderingSampleTime - renderedOrigin }
    guard let render = player.lastRenderTime, let time = player.playerTime(forNodeTime: render)
    else { return origin }
    return origin + max(0, time.sampleTime)
  }

  var position: Int? {
    guard running, let beat = beats.last(where: { $0.frame <= frame }) else { return nil }
    let subdivision = min(
      meter.subdivisions - 1,
      Int((frame - beat.frame) * Int64(meter.subdivisions) / beat.period))
    return beat.index * meter.subdivisions + subdivision
  }

  func prepare() throws {
    try work.start(for: ObjectIdentifier(self), tool: .metronome) {
      if !engine.isRunning { try engine.start() }
    } rollback: {
      stopAudio()
    }
  }

  func silence() {
    running = false
    player.stop()
    beats.removeAll()
  }

  func start(bpm: Int, meter: Meter) throws {
    silence()
    self.bpm = bpm
    self.meter = meter
    try work.start(for: ObjectIdentifier(self), tool: .metronome) {
      if !engine.isRunning { try engine.start() }
      running = true
      origin = 0
      renderedOrigin = engine.manualRenderingSampleTime
      beats = [Beat(frame: 0, index: 0, period: period)]
      queuedUntil = 0
      refresh()
      player.play()
    } rollback: {
      stopAudio()
    }
  }

  private var period: Int64 { Int64((60 * rate / Double(bpm)).rounded()) }

  func setBPM(_ value: Int) {
    bpm = value
    guard running else { return }
    let current = frame
    // Keep the next audible beat at its already promised time. Its duration uses the new BPM.
    guard let next = beats.first(where: { $0.frame > current }) else { return }
    beats.removeAll { $0.frame >= next.frame }
    beats.append(Beat(frame: next.frame, index: next.index, period: period))
    replaceQueue(at: current)
  }

  private func replaceQueue(at current: Int64) {
    // Preserve the engine timeline while replacing future buffers. Rendering can continue
    // during this main-actor operation; the node start time keeps the new queue aligned.
    let resumeTime = player.nodeTime(
      forPlayerTime: AVAudioTime(sampleTime: current - origin, atRate: rate))
    player.stop()
    origin = current
    renderedOrigin = engine.manualRenderingSampleTime
    queuedUntil = current
    refresh()
    player.play(at: resumeTime)
  }

  func refresh() {
    guard running else { return }
    let current = frame
    let horizon = current + Int64(rate * 3)
    while let last = beats.last, last.frame + last.period <= horizon + Int64(rate / 2) {
      beats.append(
        Beat(frame: last.frame + last.period, index: (last.index + 1) % meter.beats, period: period)
      )
    }
    while queuedUntil < horizon {
      let count = Int64(rate / 2)
      let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!
      buffer.frameLength = AVAudioFrameCount(count)
      let data = buffer.floatChannelData![0]
      for index in 0..<Int(count) { data[index] = 0 }
      for beat in beats where beat.frame < queuedUntil + count && beat.frame + 960 > queuedUntil {
        let start = max(queuedUntil, beat.frame)
        let end = min(queuedUntil + count, beat.frame + 960)
        for sample in start..<end {
          let elapsed = Double(sample - beat.frame) / rate
          let frequency = beat.index == 0 ? 1760.0 : 880.0
          data[Int(sample - queuedUntil)] = Float(
            0.5 * sin(2 * .pi * frequency * elapsed) * exp(-elapsed * 220))
        }
      }
      player.scheduleBuffer(
        buffer,
        at: AVAudioTime(sampleTime: queuedUntil - origin, atRate: rate))
      queuedUntil += count
    }
    // Retain the current beat and future beats, including a sounding click's tail.
    if let index = beats.lastIndex(where: { $0.frame <= current }), index > 0 {
      beats.removeFirst(index)
    }
  }

  func stop() {
    stopAudio()
    work.stop(for: ObjectIdentifier(self))
  }

  private func stopAudio() {
    silence()
    engine.stop()
  }

  /// Renders the production player and scheduler through the engine's controlled audio clock.
  func render(seconds: Double) throws -> [Float] {
    guard offline, seconds.isFinite, seconds > 0, seconds <= 10 else {
      throw CocoaError(.featureUnsupported)
    }
    if !engine.isRunning { try engine.start() }
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4096)!
    var result: [Float] = []
    let total = Int(seconds * rate)
    while result.count < total {
      refresh()
      let count = AVAudioFrameCount(min(4096, total - result.count))
      guard try engine.renderOffline(count, to: buffer) == .success else {
        throw CocoaError(.fileReadUnknown)
      }
      result.append(
        contentsOf: UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(count)))
    }
    return result
  }
}
