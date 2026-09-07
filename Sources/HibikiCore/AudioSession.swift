import AVFoundation
import Foundation

/// Owns session configuration and the transaction around a tool's audio startup.
@MainActor
public final class AudioSession {
  public static let shared = AudioSession()
  static var offline: AudioSession { AudioSession(hardware: OfflineAudioSessionHardware()) }
  let work: AudioWorkQueue
  #if os(iOS)
    private var center: NotificationCenter?
    private var observers: [NSObjectProtocol] = []
  #endif

  public init() { work = AudioWorkQueue(hardware: SystemAudioSessionHardware()) }

  init(hardware: any AudioSessionHardware) { work = AudioWorkQueue(hardware: hardware) }

  func handoff(_ change: () -> Void) {
    work.submit { [work] in work.beginHandoff() }
    change()
    work.submit { [work] in work.endHandoff() }
  }

  func start(
    for owner: AnyObject, tool: Tool,
    audio: () throws -> Void, rollback: () -> Void
  ) throws {
    // PCM injection executes analysis callbacks on MainActor. Only hardware work uses the queue.
    let owner = ObjectIdentifier(owner)
    try work.sync { try work.checkOwner(owner) }
    do {
      try work.sync {
        try work.activate(for: tool)
        work.claim(owner)
      }
      try audio()
    } catch {
      rollback()
      work.sync { work.rollbackStart(for: owner) }
      throw error
    }
  }

  func stop(for owner: AnyObject) {
    work.sync { work.stop(for: ObjectIdentifier(owner)) }
  }
  #if os(iOS)
    /// Connects system notifications to the same app interface used by tests.
    public func connect(to controller: AppController, center: NotificationCenter = .default) {
      removeObservers()
      self.center = center
      observers.append(
        center.addObserver(
          forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak controller] notification in
          let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
          let ended = raw == AVAudioSession.InterruptionType.ended.rawValue
          Task { @MainActor in
            if ended {
              controller?.interruptionEnded(shouldResume: true)
            } else {
              controller?.interruptionBegan()
            }
          }
        })
      observers.append(
        center.addObserver(
          forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
        ) { [weak controller] notification in
          let reason = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
          // Category and override notifications also result from our own record/playback changes.
          // Restarting for them creates another notification and prevents PCM from arriving.
          guard reason != AVAudioSession.RouteChangeReason.categoryChange.rawValue,
            reason != AVAudioSession.RouteChangeReason.override.rawValue
          else { return }
          Task { @MainActor in controller?.audioRouteChanged() }
        })
      observers.append(
        center.addObserver(
          forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main
        ) { [weak controller] _ in
          Task { @MainActor in controller?.audioRouteChanged() }
        })
    }

    private func removeObservers() {
      for observer in observers { center?.removeObserver(observer) }
      observers.removeAll()
      center = nil
    }

    isolated deinit {
      for observer in observers { center?.removeObserver(observer) }
    }
  #endif
}

protocol AudioSessionHardware {
  func activate(for tool: Tool) throws
  func deactivate()
}

private struct OfflineAudioSessionHardware: AudioSessionHardware {
  func activate(for tool: Tool) throws {}
  func deactivate() {}
}

private struct SystemAudioSessionHardware: AudioSessionHardware {
  func activate(for tool: Tool) throws {
    #if os(iOS)
      let session = AVAudioSession.sharedInstance()
      let options: AVAudioSession.CategoryOptions = [
        .defaultToSpeaker, .allowBluetoothA2DP, .allowAirPlay,
      ]
      // Measurement mode reduces playback level; reserve it for the tuner.
      let mode: AVAudioSession.Mode = tool == .pitchMonitor ? .measurement : .default
      if session.category != .playAndRecord || session.mode != mode
        || !session.categoryOptions.contains(options)
      {
        try session.setCategory(.playAndRecord, mode: mode, options: options)
      }
      if abs(session.preferredIOBufferDuration - 0.005) > 0.000001 {
        try session.setPreferredIOBufferDuration(0.005)
      }
      try session.setActive(true)
      if tool == .pitchMonitor,
        let builtIn = session.availableInputs?.first(where: { $0.portType == .builtInMic }),
        session.preferredInput?.uid != builtIn.uid
      {
        try session.setPreferredInput(builtIn)
      }
    #endif
  }

  func deactivate() {
    #if os(iOS)
      try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    #endif
  }
}
