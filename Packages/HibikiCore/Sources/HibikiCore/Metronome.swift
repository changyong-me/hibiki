import Foundation
import Observation

public enum Meter: String, CaseIterable, Sendable {
  case twoFour = "2/4"
  case threeFour = "3/4"
  case fourFour = "4/4"
  case fiveFour = "5/4"
  case sixEight = "6/8"

  public var positions: Int {
    switch self {
    case .twoFour: 2
    case .threeFour: 3
    case .fourFour: 4
    case .fiveFour: 5
    case .sixEight: 6
    }
  }
}

@MainActor
@Observable
public final class Metronome: ToolController {
  public private(set) var bpm = 120
  public private(set) var meter: Meter = .fourFour
  public private(set) var isPlaying = false
  public private(set) var position: Int?
  public private(set) var errorMessage: String?
  @ObservationIgnored private let output: MetronomeAudioOutput?
  @ObservationIgnored private var selected = false
  @ObservationIgnored private var active = false
  @ObservationIgnored private var interrupted = false

  public static let bpmRange = 40...200

  init(output: MetronomeAudioOutput?) {
    self.output = output
    output?.onFailure = { [weak self] in self?.failed() }
  }

  /// Values outside the range settle on its nearest end.
  public func setBPM(_ value: Int) {
    let value = min(Self.bpmRange.upperBound, max(Self.bpmRange.lowerBound, value))
    guard value != bpm else { return }
    bpm = value
    output?.setBPM(value)
    refresh()
  }

  public func setMeter(_ value: Meter) {
    guard value != meter else { return }
    meter = value
    if isPlaying { start(restart: true) }
  }

  public func start() { start(restart: false) }

  private func start(restart: Bool) {
    guard selected, active, !interrupted, !isPlaying || restart else { return }
    do {
      guard let output else { throw CocoaError(.fileNoSuchFile) }
      try output.start(bpm: bpm, meter: meter)
      isPlaying = true
      errorMessage = nil
      refresh()
    } catch {
      failed()
    }
  }

  public func stop() { stop(releaseSession: false) }

  private func stop(releaseSession: Bool) {
    if selected, active, !interrupted, !releaseSession {
      output?.silence()
    } else {
      output?.stop()
    }
    isPlaying = false
    position = nil
  }

  private func failed() {
    stop(releaseSession: true)
    errorMessage = "메트로놈 소리를 재생할 수 없습니다."
  }

  func refresh() {
    guard isPlaying else { return }
    output?.refresh()
    position = output?.position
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
    case .audioRouteChanged: stop(releaseSession: true)
    }

    guard selected, active, !interrupted else {
      stop()
      return
    }

    do {
      try output?.prepare()
      errorMessage = nil
    } catch {
      failed()
    }
  }
}
