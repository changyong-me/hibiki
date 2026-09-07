import Foundation
import Synchronization

/// All live engines and session changes use this queue. No live command waits on MainActor.
/// Mutable state is confined to the queue; sync is for construction and offline rendering.
final class AudioWorkQueue: @unchecked Sendable {
  private let queue = DispatchQueue(label: "me.changyong.Hibiki.audio", qos: .userInitiated)
  private let hardware: any AudioSessionHardware
  private var owner: ObjectIdentifier?
  private var handingOff = false
  private var sessionActive = false

  init(hardware: any AudioSessionHardware) { self.hardware = hardware }

  func submit(_ operation: @escaping @Sendable () -> Void) { queue.async(execute: operation) }

  func sync<T>(_ operation: () throws -> T) rethrows -> T { try queue.sync(execute: operation) }

  func drain() async {
    await withCheckedContinuation { continuation in
      submit { continuation.resume() }
    }
  }

  func start(
    for owner: ObjectIdentifier, tool: Tool,
    audio: () throws -> Void, rollback: () -> Void
  ) throws {
    dispatchPrecondition(condition: .onQueue(queue))
    try checkOwner(owner)
    do {
      try activate(for: tool)
      try audio()
      claim(owner)
    } catch {
      rollback()
      rollbackStart(for: owner)
      throw error
    }
  }

  func rollbackStart(for owner: ObjectIdentifier) {
    dispatchPrecondition(condition: .onQueue(queue))
    if handingOff, let previous = self.owner, previous != owner { return }
    deactivate()
  }

  func checkOwner(_ owner: ObjectIdentifier) throws {
    dispatchPrecondition(condition: .onQueue(queue))
    guard handingOff || self.owner == nil || self.owner == owner else {
      throw CocoaError(.featureUnsupported)
    }
  }

  func activate(for tool: Tool) throws {
    dispatchPrecondition(condition: .onQueue(queue))
    if owner == nil || handingOff {
      sessionActive = true
      try hardware.activate(for: tool)
    }
  }

  func claim(_ owner: ObjectIdentifier) {
    dispatchPrecondition(condition: .onQueue(queue))
    self.owner = owner
  }

  func deactivate() {
    dispatchPrecondition(condition: .onQueue(queue))
    if sessionActive { hardware.deactivate() }
    sessionActive = false
    owner = nil
  }

  func beginHandoff() {
    dispatchPrecondition(condition: .onQueue(queue))
    handingOff = true
  }

  func endHandoff() {
    dispatchPrecondition(condition: .onQueue(queue))
    handingOff = false
    if owner == nil { deactivate() }
  }

  func stop(for owner: ObjectIdentifier) {
    dispatchPrecondition(condition: .onQueue(queue))
    guard self.owner == owner else { return }
    if handingOff { self.owner = nil } else { deactivate() }
  }
}

/// Cancellation can arrive on MainActor while an engine is starting on the audio queue.
final class AudioRequest: Sendable {
  private let cancelled = Mutex(false)
  var isCancelled: Bool { cancelled.withLock { $0 } }
  func cancel() { cancelled.withLock { $0 = true } }
}
