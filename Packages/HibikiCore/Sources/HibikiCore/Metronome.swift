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
  private var selected = false
  private var active = false
  private var interrupted = false

  init(output: MetronomeAudioOutput?) {
    self.output = output
    output?.onFailure = { [weak self] in self?.failed() }
  }

  func setBPM(_ text: String) -> Bool {
    guard let value = Int(text.trimmingCharacters(in: .whitespaces)), (40...200).contains(value)
    else { return false }
    guard value != bpm else { return true }
    bpm = value
    output?.setBPM(value)
    refresh()
    return true
  }

  func adjustBPM(by delta: Int) {
    _ = setBPM(String(bpm + min(200, max(-200, delta))))
  }

  func setMeter(_ value: Meter) {
    guard value != meter else { return }
    meter = value
    if isPlaying { start(restart: true) }
  }

  func start(restart: Bool = false) {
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

  private func failed() {
    stop(releaseSession: true)
    errorMessage = "메트로놈 소리를 재생할 수 없습니다."
  }

  func stop(releaseSession: Bool = false) {
    if selected, active, !interrupted, !releaseSession {
      output?.silence()
    } else {
      output?.stop()
    }
    isPlaying = false
    position = nil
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
