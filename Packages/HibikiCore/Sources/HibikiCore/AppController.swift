import Foundation
import Observation

public enum Tool: CaseIterable, Sendable {
  case pitchMonitor
  case keyboard
  case metronome
}

@MainActor
@Observable
public final class AppController {
  public private(set) var selectedTool: Tool = .pitchMonitor
  public private(set) var isActive = false
  public let pitch: PitchMonitor
  public let keyboard: Keyboard
  public let metronome: Metronome

  /// Practice keeps the screen on; each tool already stops when hidden, inactive, or interrupted.
  public var keepsScreenAwake: Bool { metronome.isPlaying || pitch.isRunning }

  @ObservationIgnored private var isInterrupted = false
  @ObservationIgnored private let audioSession: AudioSession?

  /// Inject audio and a monotonic clock at the composition root.
  public init(
    pitchInput: (any PitchInput)? = nil,
    keyboardOutput: PianoAudioOutput? = nil,
    metronomeOutput: MetronomeAudioOutput? = nil,
    audioSession: AudioSession? = nil,
    now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
  ) {
    pitch = PitchMonitor(input: pitchInput, now: now)
    keyboard = Keyboard(output: keyboardOutput)
    metronome = Metronome(output: metronomeOutput)
    self.audioSession = audioSession
    updateAllTools()
  }

  public func select(_ tool: Tool) {
    guard tool != selectedTool else { return }
    let prepareOutputFirst = isActive && audioSession != nil && tool != .pitchMonitor
    let change = {
      let previous = self.selectedTool
      self.selectedTool = tool

      if prepareOutputFirst {
        self.update(tool)
        self.update(previous)
      } else {
        self.update(previous)
        self.update(tool)
      }
    }

    if isActive, let audioSession { audioSession.handoff(change) } else { change() }
  }

  public func setActive(_ active: Bool) {
    guard active != isActive else { return }
    isActive = active
    // iOS may omit the interruption-ended notification when the app is suspended.
    if active { isInterrupted = false }
    updateAllTools()
  }

  public func interruptionBegan() {
    isInterrupted = true
    updateAllTools()
  }

  public func interruptionEnded() {
    isInterrupted = false
    updateAllTools()
  }

  public func audioRouteChanged() {
    updateAllTools(routeChanged: true)
  }

  public func advanceTime() {
    pitch.refresh()
    metronome.refresh()
  }

  private func updateAllTools(routeChanged: Bool = false) {
    for tool in Tool.allCases { update(tool, routeChanged: routeChanged) }
  }

  private func update(_ tool: Tool, routeChanged: Bool = false) {
    let available = tool == selectedTool && isActive && !isInterrupted
    switch tool {
    case .pitchMonitor: pitch.setAvailable(available, routeChanged: routeChanged)
    case .keyboard: keyboard.setAvailable(available, routeChanged: routeChanged)
    case .metronome: metronome.setAvailable(available, routeChanged: routeChanged)
    }
  }
}
