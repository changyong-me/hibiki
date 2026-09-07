import AVFoundation
import Foundation

/// Owns session configuration and the transaction around a tool's audio startup.
@MainActor
public final class AudioSession {
  public static let shared = AudioSession()
  static var offline: AudioSession { AudioSession(hardware: OfflineAudioSessionHardware()) }
  private let hardware: any AudioSessionHardware
  private weak var owner: AnyObject?
  #if os(iOS)
    private var center: NotificationCenter?
    private var observers: [NSObjectProtocol] = []
  #endif

  public init() { hardware = SystemAudioSessionHardware() }

  init(hardware: any AudioSessionHardware) { self.hardware = hardware }

  func start(
    for owner: AnyObject, tool: Tool,
    audio: () throws -> Void, rollback: () -> Void
  ) throws {
    guard self.owner == nil || self.owner === owner else {
      throw CocoaError(.featureUnsupported)
    }
    do {
      if self.owner == nil { try hardware.activate(for: tool) }
      try audio()
      self.owner = owner
    } catch {
      rollback()
      hardware.deactivate()
      self.owner = nil
      throw error
    }
  }

  func stop(for owner: AnyObject) {
    guard self.owner === owner else { return }
    hardware.deactivate()
    self.owner = nil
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

@MainActor
protocol AudioSessionHardware {
  func activate(for tool: Tool) throws
  func deactivate()
}

private struct OfflineAudioSessionHardware: AudioSessionHardware {
  func activate(for tool: Tool) throws {}
  func deactivate() {}
}

@MainActor
private struct SystemAudioSessionHardware: AudioSessionHardware {
  func activate(for tool: Tool) throws {
    #if os(iOS)
      let session = AVAudioSession.sharedInstance()
      if tool == .pitchMonitor {
        try session.setCategory(.record, mode: .measurement)
        try session.setPreferredIOBufferDuration(0.005)
        try session.setActive(true)
        if let builtIn = session.availableInputs?.first(where: { $0.portType == .builtInMic }) {
          try session.setPreferredInput(builtIn)
        }
      } else {
        try session.setCategory(.playback, mode: .default)
        try session.setActive(true)
      }
    #endif
  }

  func deactivate() {
    #if os(iOS)
      try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    #endif
  }
}
