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

  /// Inject audio-backed tools and a monotonic clock at the composition root.
  public init(
    tools: [Tool: any ToolController] = [:],
    pitchInput: (any PitchInput)? = nil,
    keyboardOutput: PianoAudioOutput? = nil,
    metronomeOutput: MetronomeAudioOutput? = nil,
    audioSession: AudioSession? = nil,
    now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
  ) {
    pitch = tools[.pitchMonitor] as? PitchMonitor ?? PitchMonitor(input: pitchInput, now: now)
    keyboard = tools[.keyboard] as? Keyboard ?? Keyboard(output: keyboardOutput)
    metronome = tools[.metronome] as? Metronome ?? Metronome(output: metronomeOutput)
    var connectedTools = tools
    if connectedTools[.metronome] == nil { connectedTools[.metronome] = metronome }
    if connectedTools[.keyboard] == nil { connectedTools[.keyboard] = keyboard }
    if connectedTools[.pitchMonitor] == nil { connectedTools[.pitchMonitor] = pitch }
    self.tools = connectedTools
    self.now = now
    self.audioSession = audioSession
    let time = now()
    for (tool, controller) in connectedTools {
      controller.receive(.activityChanged(isActive: false), at: time)
      controller.receive(.selectionChanged(isSelected: tool == selectedTool), at: time)
    }
  }

  public func select(_ tool: Tool) {
    guard tool != selectedTool else { return }
    let prepareOutputFirst =
      isActive && audioSession != nil
      && tool != .pitchMonitor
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

  public func pressKey(_ midi: Int, touch: Int) { keyboard.press(midi, touch: touch) }

  public func releaseKey(touch: Int) { keyboard.release(touch: touch) }

  public func scrollKeyboard(to position: Double) { keyboard.scroll(to: position) }

  public func setMetronomeBPM(_ text: String) -> Bool { metronome.setBPM(text) }

  public func adjustMetronomeBPM(by delta: Int) { metronome.adjustBPM(by: delta) }

  public func setMetronomeMeter(_ meter: Meter) { metronome.setMeter(meter) }

  public func startMetronome() { metronome.start() }

  public func stopMetronome() { metronome.stop() }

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
