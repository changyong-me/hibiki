@preconcurrency import AVFoundation
import Accelerate
@preconcurrency import AudioKit
import Foundation
@preconcurrency import SoundpipeAudioKit

/// Owns one input session. PCM injection uses the same PitchTap path as the microphone.
@MainActor
public final class PitchAudioInput: PitchInput {
  public enum Source { case microphone, pcm }
  private let audioSession: AudioSession
  private let microphone: (any MicrophoneCapture)?
  private var taps: [PitchTap] = []
  private var analyzedFrames = 0
  private var candidates: [PitchSample] = []
  private var format: AVAudioFormat?
  private var handler: (@MainActor (PitchSample) -> Void)?
  private var recentSamples: [Float] = []
  private var generation = 0
  private var request: AudioRequest?
  public var onFailure: (@MainActor () -> Void)?
  private var currentAmplitude: Float = 0
  public private(set) var sampleRate: Double = 0

  public init(source: Source = .microphone, audioSession: AudioSession? = nil) {
    microphone = source == .microphone ? SystemMicrophoneCapture() : nil
    // Without a session nothing configures or activates the system audio session.
    self.audioSession = audioSession ?? .offline
  }

  init(audioSession: AudioSession, microphone: any MicrophoneCapture) {
    self.audioSession = audioSession
    self.microphone = microphone
  }

  public var permission: MicrophonePermission { microphone?.permission ?? .granted }

  public func requestPermission() async -> MicrophonePermission {
    #if os(iOS)
      _ = await AVAudioApplication.requestRecordPermission()
    #endif
    return permission
  }

  public func start(handler: @escaping @MainActor (PitchSample) -> Void) throws {
    stop()
    self.handler = handler
    guard let microphone else {
      do {
        try audioSession.start(for: self, tool: .pitchMonitor) {
        } rollback: {
          stopAudio()
        }
      } catch {
        self.handler = nil
        throw error
      }
      return
    }

    let request = AudioRequest()
    self.request = request
    let work = audioSession.work
    let tap = makeMicrophoneTap()
    work.submit { [weak self] in
      guard !request.isCancelled else { return }
      do {
        try work.start(for: ObjectIdentifier(microphone), tool: .pitchMonitor) {
          try microphone.start(tap: tap)
        } rollback: {
          microphone.stop()
        }
      } catch {
        Task { @MainActor [weak self] in
          guard let self, !request.isCancelled else { return }
          self.onFailure?()
        }
      }
    }
  }

  // AVFoundation invokes this on its audio queue, outside MainActor.
  func makeMicrophoneTap() -> @Sendable (AVAudioPCMBuffer) -> Void {
    let token = generation
    return { @Sendable [weak self] buffer in
      guard let copy = PCMDelivery(copying: buffer) else { return }
      Task { @MainActor [weak self] in
        guard let self, self.generation == token else { return }
        self.receivePCM(copy.buffer)
      }
    }
  }

  public func stop() {
    stopAudio()
    if let microphone {
      let work = audioSession.work
      work.submit {
        microphone.stop()
        work.stop(for: ObjectIdentifier(microphone))
      }
    } else {
      audioSession.stop(for: self)
    }
  }

  private func stopAudio() {
    generation += 1
    request?.cancel()
    request = nil
    taps.removeAll()
    format = nil
    recentSamples.removeAll(keepingCapacity: true)
    handler = nil
  }

  public func receivePCM(_ buffer: AVAudioPCMBuffer) {
    guard handler != nil, buffer.frameLength > 0,
      buffer.format.commonFormat == .pcmFormatFloat32, !buffer.format.isInterleaved,
      let data = buffer.floatChannelData
    else { return }

    if format != buffer.format { configure(format: buffer.format) }
    vDSP_rmsqv(data[0], 1, &currentAmplitude, vDSP_Length(buffer.frameLength))
    recentSamples.append(
      contentsOf: UnsafeBufferPointer(start: data[0], count: Int(buffer.frameLength)))
    if recentSamples.count > 8192 { recentSamples.removeFirst(recentSamples.count - 8192) }

    // PitchTap initializes each tracker from this global, so set it on the same serial actor.
    Settings.audioFormat = buffer.format
    candidates.removeAll(keepingCapacity: true)
    for (index, tap) in taps.enumerated() where analyzedFrames >= index * 2048 {
      tap.doHandleTapBlock(buffer: buffer, at: AVAudioTime(sampleTime: 0, atRate: sampleRate))
    }
    analyzedFrames += Int(buffer.frameLength)

    let audible = candidates.filter { $0.amplitude >= 0.0001 }
    let best = audible.max { left, right in
      let ratio =
        max(left.frequency, right.frequency) / max(1, min(left.frequency, right.frequency))
      if left.confidence > 0.98, right.confidence > 0.98,
        ratio > 1.5, abs(ratio - ratio.rounded()) < 0.02
      {
        return left.frequency < right.frequency
      }
      return left.confidence < right.confidence
    }
    handler?(best ?? PitchSample(frequency: 0, amplitude: 0, confidence: 0))
  }

  private func configure(format: AVAudioFormat) {
    self.format = format
    sampleRate = format.sampleRate
    recentSamples.removeAll(keepingCapacity: true)
    Settings.audioFormat = format
    analyzedFrames = 0
    // Two PitchTaps stagger the fixed 4096-frame analysis hop. Each still uses
    // the full upstream analysis window; note changes need not wait a whole hop.
    taps = (0..<2).map { _ in
      PitchTap(PCMNode(), bufferSize: 512) { [weak self] frequencies, amplitudes in
        MainActor.assumeIsolated {
          guard let self, let frequency = frequencies.first, let amplitude = amplitudes.first else {
            return
          }
          let refined = self.refine(frequency: Double(frequency))
          self.candidates.append(
            PitchSample(
              frequency: refined.frequency,
              amplitude: Double(min(amplitude, self.currentAmplitude)),
              confidence: refined.confidence))
        }
      }
    }
  }

  // PitchTap selects the fundamental. Fit its nearby period to the PCM to remove
  // the FFT estimator's low-frequency bias. This also rejects aperiodic input.
  private func refine(frequency: Double) -> (frequency: Double, confidence: Double) {
    guard frequency.isFinite, frequency >= 25, frequency <= 2200 else { return (0, 0) }
    let period = sampleRate / frequency
    let lower = max(2, Int(period * 0.88))
    let upper = Int(ceil(period * 1.12))
    guard recentSamples.count > upper + 1024 else { return (0, 0) }
    let count = min(2048, recentSamples.count - upper - 1)
    let start = recentSamples.count - count

    func correlation(_ lag: Int) -> Double {
      recentSamples.withUnsafeBufferPointer { samples in
        guard let base = samples.baseAddress else { return 0 }
        let current = base + start
        let delayed = current - lag
        var cross: Float = 0
        var energy: Float = 0
        var delayedEnergy: Float = 0
        vDSP_dotpr(current, 1, delayed, 1, &cross, vDSP_Length(count))
        vDSP_svesq(current, 1, &energy, vDSP_Length(count))
        vDSP_svesq(delayed, 1, &delayedEnergy, vDSP_Length(count))
        guard energy > 0, delayedEnergy > 0 else { return 0 }
        return Double(cross / sqrt(energy * delayedEnergy))
      }
    }

    var best = lower
    var peak = -1.0
    for lag in lower...upper {
      let score = correlation(lag)
      if score > peak {
        best = lag
        peak = score
      }
    }

    let left = correlation(best - 1)
    let right = correlation(best + 1)
    let curvature = left - 2 * peak + right
    let offset = curvature < -1e-12 ? 0.5 * (left - right) / curvature : 0
    let fittedPeriod = Double(best) + max(-0.5, min(0.5, offset))
    return (sampleRate / fittedPeriod, peak)
  }
}

private final class PCMNode: Node {
  let avAudioNode: AVAudioNode = AVAudioMixerNode()
  let connections: [any Node] = []
}

/// The audio callback creates an owned copy, then transfers it once to MainActor.
private struct PCMDelivery: @unchecked Sendable {
  let buffer: AVAudioPCMBuffer
  init?(copying source: AVAudioPCMBuffer) {
    guard let copy = AVAudioPCMBuffer(pcmFormat: source.format, frameCapacity: source.frameLength),
      let input = source.floatChannelData, let output = copy.floatChannelData
    else { return nil }
    copy.frameLength = source.frameLength
    for channel in 0..<Int(source.format.channelCount) {
      output[channel].update(from: input[channel], count: Int(source.frameLength))
    }
    buffer = copy
  }
}
