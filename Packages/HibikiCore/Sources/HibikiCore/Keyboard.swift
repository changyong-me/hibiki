import Foundation
import Observation

public struct PianoKey: Sendable {
  public let midi: Int
  public var isBlack: Bool { [1, 3, 6, 8, 10].contains(midi % 12) }
  public var label: String { PitchMonitor.noteName(for: midi) }
}

@MainActor
@Observable
public final class Keyboard {
  static let midiRange = 36...95
  public let keys = midiRange.map { PianoKey(midi: $0) }
  public private(set) var scrollPosition = 0.5
  public private(set) var pressedNotes: Set<Int> = []
  public private(set) var errorMessage: String?
  @ObservationIgnored private let output: PianoAudioOutput?
  @ObservationIgnored private var touches: [Int: Int] = [:]
  @ObservationIgnored private var isAvailable = false

  init(output: PianoAudioOutput?) {
    self.output = output
    output?.onFailure = { [weak self] in self?.failed() }
  }

  public func press(_ midi: Int, touch: Int) {
    guard isAvailable, Self.midiRange.contains(midi), touches[touch] == nil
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

  public func release(touch: Int) {
    guard let held = touches.removeValue(forKey: touch) else { return }
    if !touches.values.contains(held) {
      output?.release(note: held, channel: 0)
    }
    pressedNotes = Set(touches.values)
  }

  public func scroll(to position: Double) {
    guard position.isFinite else { return }
    scrollPosition = min(1, max(0, position))
  }

  func setAvailable(_ available: Bool, routeChanged: Bool) {
    isAvailable = available
    if !available || routeChanged { clear() }
    guard available else { return }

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
