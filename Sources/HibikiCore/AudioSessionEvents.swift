#if os(iOS)
  import AVFoundation
  import Foundation

  /// Connects system audio notifications to the same control boundary used by tests.
  @MainActor
  public final class AudioSessionEvents {
    private let center: NotificationCenter
    private var observers: [NSObjectProtocol] = []

    public init(controller: AppController, center: NotificationCenter = .default) {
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

    isolated deinit {
      for observer in observers { center.removeObserver(observer) }
    }
  }
#endif
