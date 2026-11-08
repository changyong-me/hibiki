import Foundation

@MainActor
public final class PianoAudioOutput {
  private let engine: PianoAudioEngine
  private let commands: AudioOutputCommands
  var onFailure: (() -> Void)? {
    get { commands.onFailure }
    set { commands.onFailure = newValue }
  }

  public init(offline: Bool = false, audioSession: AudioSession? = nil) throws {
    let commands = AudioOutputCommands(offline: offline, audioSession: audioSession)
    self.commands = commands
    engine = try commands.work.sync { try PianoAudioEngine(offline: offline, work: commands.work) }
  }

  func prepare() throws {
    try commands.run { [engine] in try engine.prepare() }
  }

  func start(note: Int, channel: UInt8) throws {
    try commands.run { [engine] in try engine.start(note: note, channel: channel) }
  }

  func release(note: Int, channel: UInt8) {
    try? commands.run { [engine] in engine.release(note: note, channel: channel) }
  }

  func stopAll() { commands.stop { [engine] in engine.stopAll() } }

  /// Stops the engine the way a configuration change does, outside the app's own pause.
  func stopAsSystem() { commands.work.sync { engine.stopAsSystem() } }

  /// Captures the real sampler output for controlled offline verification.
  public func render(seconds: Double) throws -> [Float] {
    guard commands.offline else { throw CocoaError(.featureUnsupported) }
    return try commands.work.sync { try engine.render(seconds: seconds) }
  }
}
