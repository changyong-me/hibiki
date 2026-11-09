import AVFoundation
import HibikiCore
import SwiftUI

@MainActor
@Observable
final class AppSession {
  let controller: AppController
  private let audioSession: AudioSession

  init() {
    let audioSession = AudioSession()
    self.audioSession = audioSession
    let piano = try? PianoAudioOutput(audioSession: audioSession)
    let metronome = try? MetronomeAudioOutput(audioSession: audioSession)
    #if DEBUG
      if let fixture = ProcessInfo.processInfo.environment["HIBIKI_PITCH_FIXTURE"] {
        controller = AppController(
          pitchInput: PreviewPitchInput(fixture: fixture), keyboardOutput: piano,
          metronomeOutput: metronome, audioSession: audioSession)
        return
      }
    #endif
    controller = AppController(
      pitchInput: PitchAudioInput(audioSession: audioSession), keyboardOutput: piano,
      metronomeOutput: metronome, audioSession: audioSession)
    audioSession.connect(to: controller)
  }
}

#if DEBUG
  @MainActor
  private final class PreviewPitchInput: PitchInput {
    let fixture: String
    var onFailure: (@MainActor () -> Void)?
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
