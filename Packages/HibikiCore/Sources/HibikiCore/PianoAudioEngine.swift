import AVFoundation
import Foundation

/// Engine state is accessed only on the shared audio work queue.
final class PianoAudioEngine: @unchecked Sendable {
  private let engine = AVAudioEngine()
  private let sampler = AVAudioUnitSampler()
  private let offline: Bool
  private let work: AudioWorkQueue
  private let bank: URL
  /// Only the app's own pause keeps the SoundFont; any other stop leaves a sine wave.
  private var pausedByApp = true
  private var configurationObserver: (any NSObjectProtocol)?

  init(offline: Bool, work: AudioWorkQueue) throws {
    self.offline = offline
    self.work = work
    engine.attach(sampler)
    let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 2)!
    engine.connect(sampler, to: engine.mainMixerNode, format: format)
    guard
      let bank = Bundle.module.url(
        forResource: "YDP-GrandPiano-20160804", withExtension: "sf2")
    else { throw CocoaError(.fileNoSuchFile) }
    self.bank = bank
    try loadPiano()
    if offline {
      try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
    }
    engine.prepare()
    // A configuration change stops the engine even while the app has it paused.
    configurationObserver = NotificationCenter.default.addObserver(
      forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
    ) { [weak self] _ in
      guard let self else { return }
      work.submit { self.pausedByApp = false }
    }
  }

  deinit {
    if let configurationObserver {
      NotificationCenter.default.removeObserver(configurationObserver)
    }
  }

  private func loadPiano() throws {
    try sampler.loadSoundBankInstrument(at: bank, program: 0, bankMSB: 0x79, bankLSB: 0)
    // The bundled YDP A4 measures about 443.84 Hz; lower it toward 440 Hz.
    sampler.globalTuning = -15
  }

  private func startEngine() throws {
    guard !engine.isRunning else { return }
    if !pausedByApp { try loadPiano() }
    try engine.start()
    pausedByApp = false
  }

  func prepare() throws {
    try work.start(for: ObjectIdentifier(self), tool: .keyboard) {
      try startEngine()
    } rollback: {
      stopAudio()
    }
  }

  func start(note: Int, channel: UInt8) throws {
    try work.start(for: ObjectIdentifier(self), tool: .keyboard) {
      try startEngine()
      // The bundled bank retains the original layer for velocity 100 only.
      sampler.startNote(UInt8(note), withVelocity: 100, onChannel: channel)
    } rollback: {
      stopAudio()
    }
  }

  func release(note: Int, channel: UInt8) {
    sampler.stopNote(UInt8(note), onChannel: channel)
  }

  func stopAll() {
    stopAudio()
    work.stop(for: ObjectIdentifier(self))
  }

  private func stopAudio() {
    for channel in UInt8(0)..<16 {
      sampler.sendController(120, withValue: 0, onChannel: channel)
    }
    // Preserve the loaded SoundFont across tool switches and interruptions.
    // An engine the system already stopped stays marked for a reload.
    if engine.isRunning {
      engine.pause()
      pausedByApp = true
    }
    AudioUnitReset(sampler.audioUnit, kAudioUnitScope_Global, 0)
  }

  /// Stops the engine the way a configuration change does, outside the app's own pause.
  func stopAsSystem() {
    engine.stop()
    NotificationCenter.default.post(name: .AVAudioEngineConfigurationChange, object: engine)
  }

  /// Captures the real sampler output for controlled offline verification.
  func render(seconds: Double) throws -> [Float] {
    guard offline, seconds.isFinite, seconds > 0, seconds <= 10 else {
      throw CocoaError(.featureUnsupported)
    }
    try startEngine()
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
