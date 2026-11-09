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
    // Without a session nothing configures or activates the system audio session.
    work = (audioSession ?? .offline).work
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
        request.cancel()
        Task { @MainActor [weak self] in
          guard let self, self.request === request else { return }
          self.onFailure?()
        }
      }
    }
  }

  func replace() {
    request.cancel()
    request = AudioRequest()
  }

  func stop(_ operation: @escaping @Sendable () -> Void) {
    replace()
    if offline { work.sync(operation) } else { work.submit(operation) }
  }
}
