import AVFoundation
import HibikiCore
import SwiftUI

@MainActor
@Observable
final class AppSession {
  let controller: AppController
  private var observers: [NSObjectProtocol] = []

  isolated deinit {
    for observer in observers { NotificationCenter.default.removeObserver(observer) }
  }

  init() {
    let piano = try? PianoAudioOutput()
    let metronome = try? MetronomeAudioOutput()
    #if DEBUG
      if let fixture = ProcessInfo.processInfo.environment["HIBIKI_PITCH_FIXTURE"] {
        controller = AppController(
          pitchInput: PreviewPitchInput(fixture: fixture), keyboardOutput: piano,
          metronomeOutput: metronome)
        return
      }
    #endif
    controller = AppController(
      pitchInput: PitchAudioInput(), keyboardOutput: piano, metronomeOutput: metronome)
    let center = NotificationCenter.default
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
        // Changing our own category is not an external device change.
        guard reason != AVAudioSession.RouteChangeReason.categoryChange.rawValue else { return }
        Task { @MainActor in controller?.audioRouteChanged() }
      })
    observers.append(
      center.addObserver(
        forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main
      ) { [weak controller] _ in
        Task { @MainActor in controller?.audioRouteChanged() }
      })
  }
}

#if DEBUG
  @MainActor
  private final class PreviewPitchInput: PitchInput {
    let fixture: String
    var permission: MicrophonePermission { fixture == "denied" ? .denied : .granted }
    init(fixture: String) { self.fixture = fixture }
    func requestPermission() async -> MicrophonePermission { permission }
    private var task: Task<Void, Never>?
    func start(handler: @escaping @MainActor (PitchSample) -> Void) throws {
      task = Task {
        while !Task.isCancelled {
          handler(PitchSample(frequency: 440, amplitude: 0.1))
          try? await Task.sleep(for: .milliseconds(50))
        }
      }
    }
    func stop() {
      task?.cancel()
      task = nil
    }
  }
#endif
