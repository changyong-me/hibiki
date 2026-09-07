import HibikiCore
import SwiftUI

struct MetronomeView: View {
  let controller: AppController

  var body: some View {
    VStack(spacing: 24) {
      Spacer()
      HStack(spacing: 8) {
        ForEach(0..<controller.metronome.meter.positions, id: \.self) { index in
          Circle()
            .fill(
              controller.metronome.position == index
                ? Color.accentColor : Color.secondary.opacity(0.3)
            )
            .frame(width: 12, height: 12)
            .accessibilityIdentifier("metronome.position.\(index + 1)")
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("현재 위치")
      .accessibilityValue(controller.metronome.position.map { String($0 + 1) } ?? "정지")
      .accessibilityIdentifier("metronome.position")
      HStack(spacing: 24) {
        tempoButton("minus", delta: -1, identifier: "metronome.decrease")
        VStack {
          Text("\(controller.metronome.bpm)")
            .font(.largeTitle.weight(.medium).scaled(by: 1.5))
            .accessibilityIdentifier("metronome.bpm")
          Text("BPM").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
        }
        tempoButton("plus", delta: 1, identifier: "metronome.increase")
      }
      Slider(
        value: Binding(
          get: { Double(controller.metronome.bpm) },
          set: { _ = controller.setMetronomeBPM(String(Int($0.rounded()))) }),
        in: 40...200
      ) {
        Text("BPM")
      } minimumValueLabel: {
        Text("40")
      } maximumValueLabel: {
        Text("200")
      }
      .font(.caption.monospacedDigit())
      .foregroundStyle(.secondary)
      .accessibilityValue("\(controller.metronome.bpm) BPM")
      .accessibilityIdentifier("metronome.tempo")
      HStack {
        Menu {
          Picker(
            "박자표",
            selection: Binding(
              get: { controller.metronome.meter }, set: { controller.setMetronomeMeter($0) })
          ) {
            ForEach(Meter.allCases, id: \.self) { meter in
              Text(meter.rawValue).tag(meter)
            }
          }
        } label: {
          Label(controller.metronome.meter.rawValue, systemImage: "chevron.up.chevron.down")
            .frame(maxWidth: .infinity)
        }
        .font(.headline)
        .buttonStyle(.glass)
        .controlSize(.large)
        .accessibilityLabel("박자표")
        .accessibilityValue(controller.metronome.meter.rawValue)
        .accessibilityIdentifier("metronome.meter")
        Button {
          if controller.metronome.isPlaying {
            controller.stopMetronome()
          } else {
            controller.startMetronome()
          }
        } label: {
          Label(
            controller.metronome.isPlaying ? "정지" : "시작",
            systemImage: controller.metronome.isPlaying ? "stop.fill" : "play.fill"
          )
          .frame(maxWidth: .infinity)
        }
        .font(.headline)
        .buttonStyle(.glassProminent)
        .controlSize(.large)
        .accessibilityIdentifier("metronome.toggle")
      }
      if let error = controller.metronome.errorMessage {
        Text(error).foregroundStyle(.red).accessibilityIdentifier("metronome.error")
      }
      Spacer()
    }
    .padding(24)
  }

  private func tempoButton(_ symbol: String, delta: Int, identifier: String) -> some View {
    Button {
      controller.adjustMetronomeBPM(by: delta)
    } label: {
      Image(systemName: symbol)
        .font(.title3.weight(.medium))
        .foregroundStyle(.primary)
        .frame(width: 44, height: 44)
    }
    .buttonStyle(.plain)
    .glassEffect(.regular.interactive(), in: .circle)
    .buttonRepeatBehavior(.enabled)
    .disabled(delta < 0 ? controller.metronome.bpm <= 40 : controller.metronome.bpm >= 200)
    .accessibilityLabel(delta < 0 ? "BPM 낮추기" : "BPM 높이기")
    .accessibilityIdentifier(identifier)
  }
}
