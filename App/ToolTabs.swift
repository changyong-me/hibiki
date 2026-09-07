import HibikiCore
import SwiftUI

struct ToolTabs: View {
  let controller: AppController
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    TabView(selection: Binding(get: { controller.selectedTool }, set: { controller.select($0) })) {
      Tab("피치 모니터", systemImage: "waveform", value: Tool.pitchMonitor) {
        PitchMonitorView(pitch: controller.pitch)
      }
      Tab("건반", systemImage: "pianokeys", value: Tool.keyboard) {
        KeyboardView(controller: controller)
      }
      Tab("메트로놈", systemImage: "metronome", value: Tool.metronome) {
        MetronomeView(controller: controller)
      }
    }
    .tint(.primary)
    .task {
      while !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(20))
        controller.advanceTime()
      }
    }
    .onChange(of: scenePhase, initial: true) { _, phase in
      controller.setActive(phase == .active)
    }
  }
}
