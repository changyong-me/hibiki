import HibikiCore
import SwiftUI

struct PitchMonitorView: View {
  let pitch: PitchMonitor
  @Environment(\.openURL) private var openURL
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    NavigationStack {
      VStack(spacing: 24) {
        Spacer(minLength: 12)
        Text(pitch.noteName)
          .font(.system(size: 80, weight: .medium, design: .rounded))
          .contentTransition(.numericText())
          .accessibilityIdentifier("pitch.note")
        VStack(spacing: 6) {
          Text(pitch.isFaded ? "소리를 기다리는 중" : String(format: "%.1f Hz", pitch.frequency))
            .accessibilityIdentifier("pitch.frequency")
          Text(pitch.isFaded ? " " : String(format: "%+.0f cent", pitch.cents))
            .accessibilityIdentifier("pitch.cents")
        }
        .font(.subheadline.monospacedDigit())
        .foregroundStyle(.secondary)
        PitchRuler(position: pitch.position)
          .opacity(pitch.isFaded ? 0.3 : 1)
          .animation(reduceMotion ? nil : .easeOut(duration: 0.032), value: pitch.position)
          .frame(height: 140)
          .accessibilityLabel("음높이 눈금")
          .accessibilityValue(pitch.neighboringNotes.joined(separator: ", "))
        if pitch.permission == .denied {
          VStack(spacing: 12) {
            Text("음높이를 측정하려면 마이크 접근을 허용해 주세요.")
              .multilineTextAlignment(.center)
              .accessibilityIdentifier("pitch.permission")
            Button("설정 열기") {
              if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(.borderedProminent)
          }
        } else if let message = pitch.errorMessage {
          Text(message).foregroundStyle(.secondary)
        }
        Spacer(minLength: 12)
      }
      .padding(.horizontal, 24)
      .frame(maxWidth: .infinity)
      .background(Color(.systemGroupedBackground))
      .navigationTitle("피치 모니터")
      .navigationBarTitleDisplayMode(.inline)
    }
  }
}

private struct PitchRuler: View, @MainActor Animatable {
  var position: Double
  var animatableData: Double {
    get { position }
    set { position = newValue }
  }

  var body: some View {
    GeometryReader { geometry in
      let spacing = geometry.size.width / 5
      let center = Int(position.rounded())
      ZStack {
        ZStack {
          Rectangle().frame(height: 1).foregroundStyle(.tertiary).offset(y: 2)
          ForEach((center * 5 - 12)...(center * 5 + 12), id: \.self) { tick in
            Rectangle()
              .fill(tick.isMultiple(of: 5) ? Color.secondary : Color.secondary.opacity(0.35))
              .frame(width: 1, height: tick.isMultiple(of: 5) ? 25 : 13)
              .offset(
                x: (Double(tick) / 5 - position) * spacing, y: tick.isMultiple(of: 5) ? -10 : -4)
          }
          ForEach((center - 2)...(center + 2), id: \.self) { midi in
            Text(PitchMonitor.noteName(for: midi))
              .font(
                .system(size: midi == center ? 17 : 13, weight: midi == center ? .medium : .regular)
              )
              .foregroundStyle(midi == center ? .primary : .secondary)
              .offset(x: (Double(midi) - position) * spacing, y: 32)
          }
        }
        .frame(width: geometry.size.width, height: geometry.size.height)
        .mask(
          LinearGradient(
            stops: [
              .init(color: .clear, location: 0), .init(color: .black, location: 0.15),
              .init(color: .black, location: 0.85), .init(color: .clear, location: 1),
            ], startPoint: .leading, endPoint: .trailing))
        Capsule().fill(.green).frame(width: 2, height: 57).offset(y: -20)
        Circle().fill(.green).frame(width: 6, height: 6).offset(y: -56)
      }
      .frame(width: geometry.size.width, height: geometry.size.height)
      .clipped()
    }
    .accessibilityElement(children: .ignore)
  }
}
