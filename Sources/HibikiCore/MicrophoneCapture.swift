@preconcurrency import AVFoundation
import Foundation

protocol MicrophoneCapture: AnyObject, Sendable {
  var permission: MicrophonePermission { get }
  func start(tap: @escaping @Sendable (AVAudioPCMBuffer, AVAudioTime) -> Void) throws
  func stop()
}

/// The audio work queue exclusively owns the engine and its tap.
final class SystemMicrophoneCapture: MicrophoneCapture, @unchecked Sendable {
  private var engine: AVAudioEngine?
  private var hasTap = false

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
    guard format.sampleRate > 0, format.channelCount > 0 else {
      throw CocoaError(.fileReadUnknown)
    }
    input.installTap(onBus: 0, bufferSize: 512, format: format, block: tap)
    hasTap = true
    engine.prepare()
    try engine.start()
  }

  func stop() {
    if let engine {
      if hasTap { engine.inputNode.removeTap(onBus: 0) }
      engine.stop()
    }
    hasTap = false
    engine = nil
  }
}
