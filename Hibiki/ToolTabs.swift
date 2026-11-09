import HibikiCore
import SwiftUI

struct ToolTabs: View {
  let controller: AppController
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    TabView(selection: Binding(get: { controller.selectedTool }, set: { controller.select($0) })) {
      Tab("튜너", systemImage: "tuningfork", value: Tool.pitchMonitor) {
        PitchMonitorView(pitch: controller.pitch)
      }
      Tab("건반", systemImage: "pianokeys", value: Tool.keyboard) {
        KeyboardView(keyboard: controller.keyboard)
      }
      Tab("메트로놈", systemImage: "metronome", value: Tool.metronome) {
        MetronomeView(metronome: controller.metronome)
      }
    }
    .tint(Theme.accent)
    .task {
      while !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(20))
        controller.advanceTime()
      }
    }
    .onChange(of: scenePhase, initial: true) { _, phase in
      controller.setActive(phase == .active)
    }
    .onChange(of: controller.keepsScreenAwake, initial: true) { _, awake in
      UIApplication.shared.isIdleTimerDisabled = awake
    }
  }
}
