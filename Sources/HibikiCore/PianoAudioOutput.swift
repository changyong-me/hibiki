import AVFoundation
import Foundation

/// Preloads the bundled instrument on the main actor, never in an audio callback.
@MainActor
public final class PianoAudioOutput {
  private let engine = AVAudioEngine()
  private let sampler = AVAudioUnitSampler()
  private let offline: Bool
  private var sessionActive = false

  public init(offline: Bool = false) throws {
    self.offline = offline
    engine.attach(sampler)
    let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 2)!
    engine.connect(sampler, to: engine.mainMixerNode, format: format)
    guard
      let bank = Bundle.module.url(
        forResource: "UprightPianoKW-small-20190703", withExtension: "sf2")
    else { throw CocoaError(.fileNoSuchFile) }
    try sampler.loadSoundBankInstrument(at: bank, program: 0, bankMSB: 0x79, bankLSB: 0)
    sampler.globalTuning = 0
    if offline {
      try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
    }
    engine.prepare()
  }

  func start(note: Int, channel: UInt8) throws {
    #if os(iOS)
      if !offline && !sessionActive {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default)
        try session.setActive(true)
        sessionActive = true
      }
    #endif
    if !engine.isRunning { try engine.start() }
    sampler.startNote(UInt8(note), withVelocity: 100, onChannel: channel)
  }

  func release(note: Int, channel: UInt8) {
    sampler.stopNote(UInt8(note), onChannel: channel)
  }

  func stopAll() {
    for channel in UInt8(0)..<16 {
      sampler.sendController(120, withValue: 0, onChannel: channel)
    }
    engine.stop()
    AudioUnitReset(sampler.audioUnit, kAudioUnitScope_Global, 0)
    #if os(iOS)
      if sessionActive {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        sessionActive = false
      }
    #endif
  }

  /// Captures the real sampler output for controlled offline verification.
  public func render(seconds: Double) throws -> [Float] {
    guard offline, seconds.isFinite, seconds > 0, seconds <= 10 else {
      throw CocoaError(.featureUnsupported)
    }
    if !engine.isRunning { try engine.start() }
    let buffer = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: 4096)!
    var samples: [Float] = []
    let total = Int(seconds * engine.manualRenderingFormat.sampleRate)
    while samples.count < total {
      let count = AVAudioFrameCount(min(4096, total - samples.count))
      let status = try engine.renderOffline(count, to: buffer)
      guard status == .success, buffer.frameLength > 0 else {
        throw CocoaError(.fileReadUnknown)
      }
      samples.append(
        contentsOf: UnsafeBufferPointer(
          start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
    }
    return samples
  }
}
