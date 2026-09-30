import Foundation

@MainActor
public final class MetronomeAudioOutput {
  private let engine: MetronomeAudioEngine
  private let commands: AudioOutputCommands
  private(set) var position: Int?
  private var refreshPending = false
  var onFailure: (() -> Void)? {
    get { commands.onFailure }
    set { commands.onFailure = newValue }
  }

  public init(offline: Bool = false, audioSession: AudioSession? = nil) throws {
    let commands = AudioOutputCommands(offline: offline, audioSession: audioSession)
    self.commands = commands
    engine = try commands.work.sync {
      try MetronomeAudioEngine(offline: offline, work: commands.work)
    }
  }

  func prepare() throws {
    try commands.run { [engine] in try engine.prepare() }
  }

  func silence() {
    commands.stop { [engine] in engine.silence() }
    position = nil
    refreshPending = false
  }

  func start(bpm: Int, meter: Meter) throws {
    commands.replace()
    position = nil
    refreshPending = false
    try commands.run { [engine] in try engine.start(bpm: bpm, meter: meter) }
  }

  func setBPM(_ value: Int) {
    try? commands.run { [engine] in engine.setBPM(value) }
  }

  func refresh() {
    if commands.offline {
      position = commands.work.sync {
        engine.refresh()
        return engine.position
      }
      return
    }
    guard !refreshPending else { return }
    refreshPending = true
    let request = commands.request
    commands.work.submit { [weak self, engine] in
      guard !request.isCancelled else { return }
      engine.refresh()
      let position = engine.position
      Task { @MainActor [weak self] in
        guard let self, !request.isCancelled else { return }
        self.position = position
        self.refreshPending = false
      }
    }
  }

  func stop() {
    commands.stop { [engine] in engine.stop() }
    position = nil
    refreshPending = false
  }

  /// Renders the production player and scheduler through the engine's controlled audio clock.
  public func render(seconds: Double) throws -> [Float] {
    guard commands.offline else { throw CocoaError(.featureUnsupported) }
    return try commands.work.sync { try engine.render(seconds: seconds) }
  }
}
