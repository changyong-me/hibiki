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
  @ScaledMetric(relativeTo: .footnote) private var noteSpacing: CGFloat = 64
  @State private var width: CGFloat = 0

  var animatableData: Double {
    get { position }
    set { position = newValue }
  }

  var body: some View {
    let halfSpan = Double(width / (2 * noteSpacing))
    let firstNote = Int(floor(position - halfSpan)) - 1
    let lastNote = Int(ceil(position + halfSpan)) + 1
    VStack(spacing: 8) {
      VStack(spacing: 12) {
        ZStack {
          ForEach(firstNote...lastNote, id: \.self) { midi in
            Text(PitchMonitor.noteName(for: midi))
              .font(.footnote)
              .foregroundStyle(.secondary)
              .fixedSize()
              .frame(maxWidth: .infinity)
              .offset(x: (Double(midi) - position) * noteSpacing)
          }
        }
        GeometryReader { geometry in
          ZStack(alignment: .bottom) {
            ForEach((firstNote * 5)...(lastNote * 5), id: \.self) { tick in
              Rectangle()
                .fill(.secondary)
                .frame(
                  width: tick.isMultiple(of: 5) ? 2 : 1,
                  height: tick.isMultiple(of: 5) ? 32 : 18
                )
                .offset(x: (Double(tick) / 5 - position) * noteSpacing)
            }
          }
          .frame(width: geometry.size.width, height: 32, alignment: .bottom)
        }
        .frame(height: 32)

      }
      .mask(
        LinearGradient(
          stops: [
            .init(color: .clear, location: 0), .init(color: .black, location: 0.15),
            .init(color: .black, location: 0.85), .init(color: .clear, location: 1),
          ], startPoint: .leading, endPoint: .trailing))
      UpwardTriangle()
        .fill(.primary)
        .frame(width: 16, height: 10)
    }
    .onGeometryChange(for: CGFloat.self) { geometry in
      geometry.size.width
    } action: {
      width = $0
    }
    .clipped()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("음높이 눈금")
    .accessibilityValue(
      (firstNote...lastNote)
        .filter { abs(Double($0) - position) <= halfSpan }
        .map { PitchMonitor.noteName(for: $0) }
        .joined(separator: ", "))
  }
}

private struct UpwardTriangle: Shape {
  func path(in rect: CGRect) -> Path {
    Path { path in
      path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
      path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
      path.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
      path.closeSubpath()
    }
  }
}
