import Foundation
import Observation

public struct PianoKey: Identifiable, Sendable {
  public let midi: Int
  public var id: Int { midi }
  public var isBlack: Bool { [1, 3, 6, 8, 10].contains(midi % 12) }
  public var label: String {
    let names = ["도", "도♯", "레", "레♯", "미", "파", "파♯", "솔", "솔♯", "라", "라♯", "시"]
    return "\((midi - 36) / 12)옥 \(names[midi % 12])"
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
  @ObservationIgnored private var touches: [Int: (note: Int, channel: UInt8)] = [:]
  @ObservationIgnored private var selected = false
  @ObservationIgnored private var active = false
  @ObservationIgnored private var interrupted = false

  public init(output: PianoAudioOutput? = nil) { self.output = output }

  func press(_ midi: Int, touch: Int) {
    guard selected, active, !interrupted, (36...95).contains(midi), touches[touch] == nil,
      let channel = (UInt8(0)..<16).first(where: { candidate in
        !touches.values.contains { $0.channel == candidate }
      })
    else { return }
    do {
      guard let output else { throw CocoaError(.fileNoSuchFile) }
      if !pressedNotes.contains(midi) { try output.start(note: midi, channel: 0) }
      touches[touch] = (midi, channel)
      pressedNotes = Set(touches.values.map(\.note))
      errorMessage = nil
    } catch {
      errorMessage = "피아노 소리를 재생할 수 없습니다."
    }
  }

  func release(touch: Int) {
    guard let held = touches.removeValue(forKey: touch) else { return }
    if !touches.values.contains(where: { $0.note == held.note }) {
      output?.release(note: held.note, channel: 0)
    }
    pressedNotes = Set(touches.values.map(\.note))
  }

  func scroll(to position: Double) {
    guard position.isFinite else { return }
    scrollPosition = min(1, max(0, position))
  }

  public func receive(_ event: ToolEvent, at time: TimeInterval) {
    switch event {
    case .selectionChanged(let value): selected = value
    case .activityChanged(let value): active = value
    case .interruptionBegan: interrupted = true
    case .interruptionEnded: interrupted = false
    case .audioRouteChanged: break
    }
    if !selected || !active || interrupted {
      clear()
    } else if case .audioRouteChanged = event {
      clear()
    }
  }

  private func clear() {
    output?.stopAll()
    touches.removeAll()
    pressedNotes.removeAll()
  }
}
