#if os(iOS)
  import AVFoundation
  import HibikiCore
  import Testing

  @MainActor
  struct AudioSessionEventsTests {
    @Test func ownSessionChangesPreserveResumedPitch() async {
      let input = TestPitchInput()
      let app = AppController(pitchInput: input)
      let center = NotificationCenter()
      let session = AudioSession()
      session.connect(to: app, center: center)
      app.setActive(true)
      for tool in [Tool.keyboard, .metronome] {
        app.select(tool)
        app.select(.pitchMonitor)
        input.send(frequency: 440, amplitude: 0.1)
        for reason in [AVAudioSession.RouteChangeReason.categoryChange, .override] {
          center.post(
            name: AVAudioSession.routeChangeNotification, object: nil,
            userInfo: [AVAudioSessionRouteChangeReasonKey: reason.rawValue])
          for _ in 0..<10 { await Task.yield() }
          #expect(app.pitch.noteName == "A4")
          #expect(app.pitch.isRunning)
        }
      }
      withExtendedLifetime(session) {}
    }

    @Test func externalRouteChangesStillRestartSelectedPitch() async {
      let input = TestPitchInput()
      let app = AppController(pitchInput: input)
      let center = NotificationCenter()
      let session = AudioSession()
      session.connect(to: app, center: center)
      app.setActive(true)
      for reason in [
        AVAudioSession.RouteChangeReason.newDeviceAvailable,
        .oldDeviceUnavailable, .wakeFromSleep, .noSuitableRouteForCategory,
        .routeConfigurationChange,
      ] {
        input.send(frequency: 440, amplitude: 0.1)
        center.post(
          name: AVAudioSession.routeChangeNotification, object: nil,
          userInfo: [AVAudioSessionRouteChangeReasonKey: reason.rawValue])
        for _ in 0..<10 { await Task.yield() }
        #expect(app.pitch.noteName == "—")
        #expect(app.pitch.isRunning)
        input.send(frequency: 659.255, amplitude: 0.1)
        #expect(app.pitch.noteName == "E5")
      }
      withExtendedLifetime(session) {}
    }
  }
#endif
