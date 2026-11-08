import Foundation
import Observation

public enum MicrophonePermission: Sendable {
  case undetermined, denied, granted
}

public struct PitchSample: Sendable {
  public let frequency: Double
  public let amplitude: Double
  public let confidence: Double

  public init(frequency: Double, amplitude: Double, confidence: Double = 1) {
    self.frequency = frequency
    self.amplitude = amplitude
    self.confidence = confidence
  }
}

@MainActor
public protocol PitchInput: AnyObject {
  var permission: MicrophonePermission { get }
  var onFailure: (@MainActor () -> Void)? { get set }
  func requestPermission() async -> MicrophonePermission
  func start(handler: @escaping @MainActor (PitchSample) -> Void) throws
  func stop()
}

extension PitchInput {
  public var onFailure: (@MainActor () -> Void)? {
    get { nil }
    set { _ = newValue }
  }
}

@MainActor
@Observable
public final class PitchMonitor: ToolController {
  public private(set) var noteName = "—"
  public private(set) var frequency: Double = 0
  public private(set) var cents: Double = 0
  public private(set) var position: Double = 69
  public private(set) var isFaded = true
  public private(set) var isRunning = false
  public private(set) var permission: MicrophonePermission = .undetermined
  public private(set) var errorMessage: String?

  @ObservationIgnored private let input: (any PitchInput)?
  @ObservationIgnored private let now: () -> TimeInterval
  @ObservationIgnored private var selected = false
  @ObservationIgnored private var active = false
  @ObservationIgnored private var interrupted = false
  @ObservationIgnored private var invalidSince: TimeInterval?
  @ObservationIgnored private var lastValid: TimeInterval?
  @ObservationIgnored private var lastMeasurement: Double?
  @ObservationIgnored private var permissionTask: Task<Void, Never>?

  public init(input: (any PitchInput)?, now: @escaping () -> TimeInterval) {
    self.input = input
    self.now = now
    input?.onFailure = { [weak self] in self?.failed() }
  }

  public func receive(_ event: ToolEvent, at time: TimeInterval) {
    switch event {
    case .selectionChanged(let value): selected = value
    case .activityChanged(let value):
      active = value
      // Returning to the foreground retries even if the system never ends the interruption.
      if value { interrupted = false }
    case .interruptionBegan: interrupted = true
    case .interruptionEnded: interrupted = false
    case .audioRouteChanged: stop()
    }
    reconcile()
  }

  public func refresh() {
    if let invalidSince, now() - invalidSince >= 1.0 {
      noteName = "—"
      isFaded = true
    }
    // A missing callback is also a loss of input.
    if invalidSince == nil, let lastValid, now() - lastValid >= 1.0 {
      noteName = "—"
      isFaded = true
    }
  }

  private func reconcile() {
    guard let input else { return }
    permission = input.permission
    guard selected, active, !interrupted else {
      stop()
      return
    }
    guard permission == .granted else {
      stop()
      if permission == .undetermined, permissionTask == nil {
        permissionTask = Task { [weak self] in
          _ = await input.requestPermission()
          guard let self else { return }
          self.permissionTask = nil
          self.reconcile()
        }
      }
      return
    }
    guard !isRunning else { return }
    do {
      isRunning = true
      try input.start { [weak self] sample in self?.accept(sample) }
      errorMessage = nil
    } catch {
      failed()
    }
  }

  private func failed() {
    stop()
    errorMessage = "마이크 입력을 시작할 수 없습니다."
  }

  private func stop() {
    input?.stop()
    isRunning = false
    noteName = "—"
    isFaded = true
    invalidSince = nil
    lastValid = nil
    lastMeasurement = nil
  }

  private func accept(_ sample: PitchSample) {
    guard isRunning else { return }
    let time = now()
    guard sample.frequency.isFinite, sample.frequency >= 30.5, sample.frequency <= 2110,
      sample.amplitude.isFinite, sample.amplitude >= 0.0001,
      sample.confidence.isFinite, sample.confidence >= 0.8
    else {
      if invalidSince == nil { invalidSince = time }
      refresh()
      return
    }
    let measured = 69 + 12 * log2(sample.frequency / 440)
    // Compare measurements, not the lagging display position, to keep glides even.
    if !isFaded, invalidSince == nil, let lastMeasurement,
      abs(measured - lastMeasurement) < 0.15
    {
      position += 0.5 * (measured - position)
    } else {
      position = measured
    }
    lastMeasurement = measured
    frequency = 440 * pow(2, (position - 69) / 12)
    cents = (position - position.rounded()) * 100
    noteName = Self.noteName(for: Int(position.rounded()))
    isFaded = false
    invalidSince = nil
    lastValid = time
  }

  public static func noteName(for midi: Int) -> String {
    let names = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]
    return names[(midi % 12 + 12) % 12] + String(midi / 12 - 1)
  }
}
