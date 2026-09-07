import AVFoundation
import Foundation
import Synchronization
import Testing

@testable import HibikiCore

struct MicrophonePCMStreamTests {
  @Test func sampleBufferPreservesOrderAcrossWrapAndOverflow() {
    let buffer = MicrophoneSampleBuffer(capacity: 8)
    #expect(push(Array(0..<6).map(Float.init), into: buffer))
    var output = [Float](repeating: -1, count: 4)
    #expect(output.withUnsafeMutableBufferPointer { buffer.pop(into: $0.baseAddress!, count: 4) })
    #expect(output == [0, 1, 2, 3])
    #expect(push(Array(6..<12).map(Float.init), into: buffer))
    #expect(!push([99], into: buffer))
    output = [Float](repeating: -1, count: 8)
    #expect(output.withUnsafeMutableBufferPointer { buffer.pop(into: $0.baseAddress!, count: 8) })
    #expect(output == Array(4..<12).map(Float.init))
    #expect(!output.withUnsafeMutableBufferPointer { buffer.pop(into: $0.baseAddress!, count: 1) })
  }

  @Test func hardwareBlocksFormOrderedAnalysisBuffers() async throws {
    let received = Mutex<[[Float]]>([])
    let stream = try MicrophonePCMStream(sampleRate: 48_000) { buffer, _ in
      let samples = Array(
        UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
      received.withLock { $0.append(samples) }
    }
    #expect(push(Array(0..<256).map(Float.init), into: stream.samples))
    stream.start()
    defer { stream.stop() }
    try await Task.sleep(for: .milliseconds(20))
    #expect(received.withLock { $0.isEmpty })
    #expect(push(Array(256..<768).map(Float.init), into: stream.samples))
    let deadline = ContinuousClock.now + .seconds(1)
    while received.withLock({ $0.count }) < 1, ContinuousClock.now < deadline {
      try await Task.sleep(for: .milliseconds(1))
    }
    #expect(received.withLock { $0 == [Array(0..<512).map(Float.init)] })
    #expect(push(Array(768..<1536).map(Float.init), into: stream.samples))
    while received.withLock({ $0.count }) < 3, ContinuousClock.now < deadline {
      try await Task.sleep(for: .milliseconds(1))
    }
    #expect(received.withLock { $0.count == 3 && $0.allSatisfy { $0.count == 512 } })
    #expect(received.withLock { $0.flatMap { $0 } == Array(0..<1536).map(Float.init) })
  }

  #if os(iOS)
    @MainActor
    @Test(.enabled(if: ProcessInfo.processInfo.environment["HIBIKI_TEST_LIVE_MICROPHONE"] == "1"))
    func microphoneDeliversContinuouslyOnDevice() async throws {
      let session = AudioSession()
      let input = PitchAudioInput(audioSession: session)
      try #require(input.permission == .granted)
      var arrivals: [TimeInterval] = []
      try input.start { _ in arrivals.append(ProcessInfo.processInfo.systemUptime) }
      await session.work.drain()
      try await Task.sleep(for: .seconds(2))
      input.stop()
      await session.work.drain()
      let first = try #require(arrivals.first)
      let steady = arrivals.filter { $0 > first + 0.5 }
      let intervals = zip(steady, steady.dropFirst()).map { $1 - $0 }.sorted()
      try #require(intervals.count > 40)
      let median = intervals[intervals.count / 2]
      print("Live microphone: median=\(median * 1000)ms, callbacks=\(intervals.count)")
      #expect(median < 0.025)
      #expect(intervals[Int(Double(intervals.count) * 0.95)] < 0.04)
    }
  #endif

  private func push(_ samples: [Float], into buffer: MicrophoneSampleBuffer) -> Bool {
    samples.withUnsafeBufferPointer { buffer.push($0.baseAddress!, count: $0.count) }
  }
}
