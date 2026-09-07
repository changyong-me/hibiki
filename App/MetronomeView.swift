import HibikiCore
import SwiftUI

struct MetronomeView: View {
  let controller: AppController
  @State private var editingBPM = false
  @State private var draftBPM = ""
  @State private var invalidBPM = false

  var body: some View {
    NavigationStack {
      VStack(spacing: 32) {
        Spacer()
        HStack(spacing: 24) {
          tempoButton("−", delta: -1, identifier: "metronome.decrease")
          Button {
            draftBPM = String(controller.metronome.bpm)
            editingBPM = true
          } label: {
            VStack(spacing: 4) {
              Text("\(controller.metronome.bpm)").font(
                .system(size: 72, weight: .light).monospacedDigit())
              Text("BPM").font(.caption).foregroundStyle(.secondary)
            }
          }
          .accessibilityLabel("BPM")
          .accessibilityValue(String(controller.metronome.bpm))
          .accessibilityIdentifier("metronome.bpm")
          tempoButton("+", delta: 1, identifier: "metronome.increase")
        }
        Picker(
          "박자표",
          selection: Binding(
            get: { controller.metronome.meter }, set: { controller.setMetronomeMeter($0) })
        ) {
          ForEach(Meter.allCases, id: \.self) { meter in
            Text(meter.rawValue).tag(meter)
          }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("metronome.meter")
        Text(controller.metronome.meter == .sixEight ? "점4분음표 = 1박" : "4분음표 = 1박")
          .font(.subheadline).foregroundStyle(.secondary)
        HStack(spacing: 16) {
          ForEach(0..<controller.metronome.meter.positions, id: \.self) { index in
            Text("\(index + 1)")
              .font(.title3.monospacedDigit())
              .frame(maxWidth: .infinity, minHeight: 44)
              .background(
                controller.metronome.position == index
                  ? Color.accentColor : Color.secondary.opacity(0.12), in: Circle()
              )
              .foregroundStyle(controller.metronome.position == index ? .white : .primary)
              .accessibilityIdentifier("metronome.position.\(index + 1)")
          }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("현재 위치")
        .accessibilityValue(controller.metronome.position.map { String($0 + 1) } ?? "정지")
        .accessibilityIdentifier("metronome.position")
        Button(controller.metronome.isPlaying ? "정지" : "시작") {
          if controller.metronome.isPlaying {
            controller.stopMetronome()
          } else {
            controller.startMetronome()
          }
        }
        .font(.title2)
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .accessibilityIdentifier("metronome.toggle")
        if let error = controller.metronome.errorMessage {
          Text(error).foregroundStyle(.red).accessibilityIdentifier("metronome.error")
        }
        Spacer()
      }
      .padding(24)
      .navigationTitle("메트로놈")
      .alert("BPM 입력", isPresented: $editingBPM) {
        TextField("40~200", text: $draftBPM).keyboardType(.numberPad)
        Button("적용") { invalidBPM = !controller.setMetronomeBPM(draftBPM) }
        Button("취소", role: .cancel) {}
      } message: {
        Text("40~200 사이의 정수를 입력하세요.")
      }
      .alert("BPM을 확인하세요", isPresented: $invalidBPM) {
        Button("확인", role: .cancel) {}
      } message: {
        Text("40~200 사이의 정수만 사용할 수 있습니다.")
      }
    }
  }

  private func tempoButton(_ title: String, delta: Int, identifier: String) -> some View {
    Button(title) { controller.adjustMetronomeBPM(by: delta) }
      .font(.largeTitle)
      .frame(minWidth: 44, minHeight: 44)
      .buttonRepeatBehavior(.enabled)
      .accessibilityLabel(delta < 0 ? "BPM 낮추기" : "BPM 높이기")
      .accessibilityIdentifier(identifier)
  }
}
