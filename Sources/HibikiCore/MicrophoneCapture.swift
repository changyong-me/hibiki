@preconcurrency import AVFoundation
import Foundation

protocol MicrophoneCapture: AnyObject, Sendable {
  var permission: MicrophonePermission { get }
  func start(tap: @escaping @Sendable (AVAudioPCMBuffer, AVAudioTime) -> Void) throws
  func stop()
}

/// The audio work queue exclusively owns the engine and its sink.
final class SystemMicrophoneCapture: MicrophoneCapture, @unchecked Sendable {
  private var engine: AVAudioEngine?
  private var stream: MicrophonePCMStream?

  var permission: MicrophonePermission {
    #if os(iOS)
      switch AVAudioApplication.shared.recordPermission {
      case .granted: .granted
      case .denied: .denied
      default: .undetermined
      }
    #else
      .denied
    #endif
  }

  func start(tap: @escaping @Sendable (AVAudioPCMBuffer, AVAudioTime) -> Void) throws {
    let engine = AVAudioEngine()
    self.engine = engine
    let input = engine.inputNode
    let format = input.outputFormat(forBus: 0)
    guard format.sampleRate > 0, format.channelCount > 0,
      format.commonFormat == .pcmFormatFloat32, !format.isInterleaved
    else {
      throw CocoaError(.fileReadUnknown)
    }
    let stream = try MicrophonePCMStream(sampleRate: format.sampleRate, deliver: tap)
    self.stream = stream
    // Audio taps batch at least 100 ms. The sink receives each hardware I/O cycle.
    let sink = AVAudioSinkNode { _, frames, buffers in
      if buffers.pointee.mNumberBuffers > 0, let data = buffers.pointee.mBuffers.mData {
        stream.samples.push(data.assumingMemoryBound(to: Float.self), count: Int(frames))
      }
      return noErr
    }
    engine.attach(sink)
    engine.connect(input, to: sink, format: format)
    engine.prepare()
    try engine.start()
    stream.start()
  }

  func stop() {
    engine?.stop()
    stream?.stop()
    stream = nil
    engine = nil
  }
}
