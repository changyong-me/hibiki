import Foundation
import Observation

public enum Tool: String, CaseIterable, Sendable {
  case pitchMonitor
  case keyboard
  case metronome
}

/// Events cross the app boundary. Each tool owns its audio start/stop policy.
public enum ToolEvent: Sendable {
  case selectionChanged(isSelected: Bool)
  case activityChanged(isActive: Bool)
  case interruptionBegan
  case interruptionEnded(shouldResume: Bool)
  case audioRouteChanged
}

@MainActor
public protocol ToolController: AnyObject {
  func receive(_ event: ToolEvent, at time: TimeInterval)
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

  @ObservationIgnored private let tools: [Tool: any ToolController]
  @ObservationIgnored private let now: () -> TimeInterval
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
    tools = [.pitchMonitor: pitch, .keyboard: keyboard, .metronome: metronome]
    self.now = now
    self.audioSession = audioSession

    let time = now()
    for (tool, controller) in tools {
      controller.receive(.activityChanged(isActive: false), at: time)
      controller.receive(.selectionChanged(isSelected: tool == selectedTool), at: time)
    }
  }

  public func select(_ tool: Tool) {
    guard tool != selectedTool else { return }
    let prepareOutputFirst = isActive && audioSession != nil && tool != .pitchMonitor
    let change = {
      let time = self.now()
      let previous = self.selectedTool
      self.selectedTool = tool

      if prepareOutputFirst {
        self.tools[tool]?.receive(.selectionChanged(isSelected: true), at: time)
        self.tools[previous]?.receive(.selectionChanged(isSelected: false), at: time)
      } else {
        self.tools[previous]?.receive(.selectionChanged(isSelected: false), at: time)
        self.tools[tool]?.receive(.selectionChanged(isSelected: true), at: time)
      }
    }

    if isActive, let audioSession { audioSession.handoff(change) } else { change() }
  }

  public func setActive(_ active: Bool) {
    guard active != isActive else { return }
    isActive = active
    broadcast(.activityChanged(isActive: active))
  }

  public func interruptionBegan() {
    broadcast(.interruptionBegan)
  }

  public func interruptionEnded(shouldResume: Bool) {
    broadcast(.interruptionEnded(shouldResume: shouldResume))
  }

  public func audioRouteChanged() {
    broadcast(.audioRouteChanged)
  }

  public func advanceTime() {
    pitch.refresh()
    metronome.refresh()
  }

  private func broadcast(_ event: ToolEvent) {
    let time = now()
    for controller in tools.values {
      controller.receive(event, at: time)
    }
  }
}
