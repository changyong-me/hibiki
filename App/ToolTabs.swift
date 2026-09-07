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
        ToolPlaceholder(title: "건반", symbol: "pianokeys", identifier: "keyboard")
      }
      Tab("메트로놈", systemImage: "metronome", value: Tool.metronome) {
        ToolPlaceholder(title: "메트로놈", symbol: "metronome", identifier: "metronome")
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

private struct ToolPlaceholder: View {
  let title: String
  let symbol: String
  let identifier: String

  var body: some View {
    NavigationStack {
      ContentUnavailableView {
        Label(title, systemImage: symbol)
      } description: {
        Text("이 도구는 아직 구현되지 않았습니다.")
      }
      .accessibilityIdentifier("screen.\(identifier)")
      .navigationTitle(title)
    }
  }
}
