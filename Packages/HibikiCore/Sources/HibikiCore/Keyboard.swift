import Foundation
import Observation

public struct PianoKey: Identifiable, Sendable {
  public let midi: Int
  public var id: Int { midi }
  public var isBlack: Bool { [1, 3, 6, 8, 10].contains(midi % 12) }
  public var label: String {
    let names = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]
    return "\(names[midi % 12])\(midi / 12 - 1)"
  }
}

@MainActor
@Observable
public final class Keyboard: ToolController {
  public let keys = (36...95).map { PianoKey(midi: $0) }
  public private(set) var scrollPosition = 0.5

  public private(set) var pressedNotes: Set<Int> = []
  public private(set) var errorMessage: String?
  @ObservationIgnored private let output: PianoAudioOutput?
  @ObservationIgnored private var touches: [Int: Int] = [:]
  @ObservationIgnored private var selected = false
  @ObservationIgnored private var active = false
  @ObservationIgnored private var interrupted = false

  public init(output: PianoAudioOutput? = nil) {
    self.output = output
    output?.onFailure = { [weak self] in self?.failed() }
  }

  func press(_ midi: Int, touch: Int) {
    guard selected, active, !interrupted, (36...95).contains(midi), touches[touch] == nil
    else { return }
    do {
      guard let output else { throw CocoaError(.fileNoSuchFile) }
      if !pressedNotes.contains(midi) { try output.start(note: midi, channel: 0) }
      touches[touch] = midi
      pressedNotes = Set(touches.values)
      errorMessage = nil
    } catch {
      failed()
    }
  }

  func release(touch: Int) {
    guard let held = touches.removeValue(forKey: touch) else { return }
    if !touches.values.contains(held) {
      output?.release(note: held, channel: 0)
    }
    pressedNotes = Set(touches.values)
  }

  func scroll(to position: Double) {
    guard position.isFinite else { return }
    scrollPosition = min(1, max(0, position))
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
    case .audioRouteChanged: break
    }
    if !selected || !active || interrupted {
      clear()
      return
    }
    if case .audioRouteChanged = event { clear() }
    do {
      try output?.prepare()
      errorMessage = nil
    } catch {
      failed()
    }
  }

  private func failed() {
    clear()
    errorMessage = "피아노 소리를 재생할 수 없습니다."
  }

  private func clear() {
    output?.stopAll()
    touches.removeAll()
    pressedNotes.removeAll()
  }
}
