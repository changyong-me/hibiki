import Foundation

/// MainActor submits commands; their engine work and session transitions remain ordered.
@MainActor
final class AudioOutputCommands {
  let work: AudioWorkQueue
  let offline: Bool
  private(set) var request = AudioRequest()
  var onFailure: (() -> Void)?

  init(offline: Bool, audioSession: AudioSession?) {
    self.offline = offline
    work = (audioSession ?? (offline ? .offline : .shared)).work
  }

  func run(_ operation: @escaping @Sendable () throws -> Void) throws {
    if offline {
      try work.sync(operation)
      return
    }
    let request = request
    work.submit { [weak self] in
      guard !request.isCancelled else { return }
      do {
        try operation()
      } catch {
        Task { @MainActor [weak self] in
          guard !request.isCancelled else { return }
          self?.onFailure?()
        }
      }
    }
  }

  func stop(_ operation: @escaping @Sendable () -> Void) {
    request.cancel()
    request = AudioRequest()
    if offline { work.sync(operation) } else { work.submit(operation) }
  }
}
