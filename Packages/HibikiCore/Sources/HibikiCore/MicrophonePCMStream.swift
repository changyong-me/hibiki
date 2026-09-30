@preconcurrency import AVFoundation
import Foundation
import Synchronization

/// The sink only copies samples. Allocation and delivery run off the real-time audio thread.
final class MicrophonePCMStream: @unchecked Sendable {
  let samples = MicrophoneSampleBuffer(capacity: 16_384)
  private let queue = DispatchQueue(label: "me.changyong.Hibiki.microphone", qos: .userInitiated)
  private let buffer: AVAudioPCMBuffer
  private let deliver: @Sendable (AVAudioPCMBuffer, AVAudioTime) -> Void
  private var timer: DispatchSourceTimer?
  private var sampleTime: Int64 = 0

  init(
    sampleRate: Double,
    deliver: @escaping @Sendable (AVAudioPCMBuffer, AVAudioTime) -> Void
  ) throws {
    guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
      let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 512)
    else { throw CocoaError(.fileReadUnknown) }
    self.buffer = buffer
    self.deliver = deliver
    buffer.frameLength = 512
  }

  func start() {
    let timer = DispatchSource.makeTimerSource(queue: queue)
    timer.schedule(deadline: .now(), repeating: .milliseconds(5), leeway: .milliseconds(1))
    timer.setEventHandler { [weak self] in self?.drain() }
    self.timer = timer
    timer.resume()
  }

  func stop() {
    timer?.cancel()
    timer = nil
  }

  private func drain() {
    guard let output = buffer.floatChannelData?[0] else { return }
    while samples.pop(into: output, count: 512) {
      deliver(buffer, AVAudioTime(sampleTime: sampleTime, atRate: buffer.format.sampleRate))
      sampleTime += 512
    }
  }
}

/// One producer and one consumer own separate indices. A full buffer drops the new block.
final class MicrophoneSampleBuffer: @unchecked Sendable {
  private let samples: UnsafeMutablePointer<Float>
  private let capacity: Int
  private let written = Atomic<Int>(0)
  private let consumed = Atomic<Int>(0)

  init(capacity: Int) {
    precondition(capacity > 0)
    self.capacity = capacity
    samples = .allocate(capacity: capacity)
    samples.initialize(repeating: 0, count: capacity)
  }

  deinit {
    samples.deinitialize(count: capacity)
    samples.deallocate()
  }

  @discardableResult
  func push(_ input: UnsafePointer<Float>, count: Int) -> Bool {
    let end = written.load(ordering: .relaxed)
    let start = consumed.load(ordering: .acquiring)
    guard count > 0, count <= capacity - (end - start) else { return false }
    let offset = end % capacity
    let first = min(count, capacity - offset)
    samples.advanced(by: offset).update(from: input, count: first)
    samples.update(from: input.advanced(by: first), count: count - first)
    written.store(end + count, ordering: .releasing)
    return true
  }

  func pop(into output: UnsafeMutablePointer<Float>, count: Int) -> Bool {
    let start = consumed.load(ordering: .relaxed)
    let end = written.load(ordering: .acquiring)
    guard count > 0, count <= end - start else { return false }
    let offset = start % capacity
    let first = min(count, capacity - offset)
    output.update(from: samples.advanced(by: offset), count: first)
    output.advanced(by: first).update(from: samples, count: count - first)
    consumed.store(start + count, ordering: .releasing)
    return true
  }
}
