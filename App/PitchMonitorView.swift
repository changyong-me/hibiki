import HibikiCore
import SwiftUI

struct PitchMonitorView: View {
  let pitch: PitchMonitor
  @Environment(\.openURL) private var openURL
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    if pitch.permission == .denied {
      ContentUnavailableView {
        Label("마이크 접근이 꺼져 있습니다", systemImage: "mic.slash")
      } description: {
        Text("튜너를 사용하려면 설정에서 마이크 접근을 허용해 주세요.")
          .accessibilityIdentifier("pitch.permission")
      } actions: {
        Button("설정 열기") {
          if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        }
      }
    } else {
      measurement
    }
  }

  private var measurement: some View {
    VStack(spacing: 24) {
      PitchRuler(position: pitch.position)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.032), value: pitch.position)
        .accessibilityLabel("음높이 눈금")
        .accessibilityValue(pitch.neighboringNotes.joined(separator: ", "))
      VStack {
        Text(pitch.noteName)
          .font(.largeTitle.weight(.medium).scaled(by: 1.5))
          .contentTransition(.numericText())
          .accessibilityIdentifier("pitch.note")
        Text(
          pitch.errorMessage
            ?? (pitch.isFaded ? "소리를 기다리는 중" : String(format: "%.1f Hz", pitch.frequency))
        )
        .accessibilityIdentifier("pitch.frequency")
        .font(.subheadline.monospacedDigit())
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
      }
    }
    .padding(.horizontal, 24)
    .padding(.vertical, 12)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

private struct PitchRuler: View, @MainActor Animatable {
  var position: Double
  var animatableData: Double {
    get { position }
    set { position = newValue }
  }

  var body: some View {
    let center = Int(position.rounded())
    VStack(spacing: 8) {
      DownwardTriangle()
        .fill(.primary)
        .frame(width: 16, height: 10)
      VStack(spacing: 22) {
        GeometryReader { geometry in
          let spacing = geometry.size.width / 5
          ZStack(alignment: .top) {
            ForEach((center * 5 - 12)...(center * 5 + 12), id: \.self) { tick in
              Rectangle()
                .fill(.secondary)
                .frame(
                  width: tick.isMultiple(of: 5) ? 2 : 1,
                  height: tick.isMultiple(of: 5) ? 32 : 18
                )
                .offset(x: (Double(tick) / 5 - position) * spacing)
            }
          }
          .frame(width: geometry.size.width, alignment: .top)
        }
        .frame(height: 32)
        ZStack {
          ForEach((center - 2)...(center + 2), id: \.self) { midi in
            Text(PitchMonitor.noteName(for: midi))
              .font(.footnote)
              .foregroundStyle(.secondary)
              .fixedSize()
              .frame(maxWidth: .infinity)
              .visualEffect { content, geometry in
                content.offset(x: (Double(midi) - position) * geometry.size.width / 5)
              }
          }
        }
      }
      .mask(
        LinearGradient(
          stops: [
            .init(color: .clear, location: 0), .init(color: .black, location: 0.15),
            .init(color: .black, location: 0.85), .init(color: .clear, location: 1),
          ], startPoint: .leading, endPoint: .trailing))
    }
    .clipped()
    .accessibilityElement(children: .ignore)
  }
}

private struct DownwardTriangle: Shape {
  func path(in rect: CGRect) -> Path {
    Path { path in
      path.move(to: CGPoint(x: rect.minX, y: rect.minY))
      path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
      path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
      path.closeSubpath()
    }
  }
}
