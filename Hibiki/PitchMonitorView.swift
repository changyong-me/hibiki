import HibikiCore
import SwiftUI

struct PitchMonitorView: View {
  let pitch: PitchMonitor
  @Environment(\.openURL) private var openURL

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
        .buttonStyle(.glassProminent)
      }
    } else {
      measurement
    }
  }

  private var measurement: some View {
    // The dial arches over the reading like a gauge.
    VStack(spacing: 40) {
      PitchRuler(
        position: pitch.position, noteName: pitch.noteName, cents: pitch.cents,
        isFaded: pitch.isFaded)
      HeroReading { size in
        hero(size: size)
      } caption: {
        readout
      }
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 16)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .animation(.smooth(duration: 0.3), value: pitch.isFaded)
  }

  @ViewBuilder private func hero(size: CGFloat) -> some View {
    if pitch.isFaded {
      Image(systemName: "waveform")
        .symbolEffect(.variableColor.iterative.dimInactiveLayers, isActive: pitch.isRunning)
        .heroPlaceholder(size: size)
        .transition(.blurReplace)
        .accessibilityHidden(true)
    } else {
      NoteNameText(name: pitch.noteName, size: size)
        .contentTransition(.numericText())
        .animation(.snappy(duration: 0.2), value: pitch.noteName)
        .transition(.blurReplace)
        .accessibilityLabel(pitch.noteName)
        .accessibilityIdentifier("pitch.note")
    }
  }

  private var readout: some View {
    Text(
      pitch.errorMessage
        ?? (pitch.isFaded ? "소리를 기다리는 중" : String(format: "%.1f Hz", pitch.frequency))
    )
    .accessibilityIdentifier("pitch.frequency")
    .foregroundStyle(pitch.errorMessage == nil ? Color.secondary : Color.red)
  }
}

private struct PitchRuler: View {
  let position: Double
  let noteName: String
  let cents: Double
  let isFaded: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  @ScaledMetric(relativeTo: .footnote) private var noteSpacing: CGFloat = 80
  @State private var width: CGFloat = 0

  var body: some View {
    VStack(spacing: 6) {
      PointerTriangle()
        .fill(isFaded ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.primary))
        .frame(width: 14, height: 9)
      PitchRulerDrawing(
        position: position, noteSpacing: noteSpacing,
        animated: !reduceMotion && scenePhase == .active
      )
      .mask(
        LinearGradient(
          stops: [
            .init(color: .clear, location: 0), .init(color: .black, location: 0.2),
            .init(color: .black, location: 0.8), .init(color: .clear, location: 1),
          ], startPoint: .leading, endPoint: .trailing)
      )
      .opacity(isFaded ? 0.35 : 1)
    }
    .onGeometryChange(for: CGFloat.self) { geometry in
      geometry.size.width
    } action: {
      width = $0
    }
    // The dial's ends fall beside the reading below, so only its center needs the room.
    .padding(.bottom, -PitchRulerCanvas.sag(forWidth: width))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("음높이 눈금")
    .accessibilityValue(accessibilityValue)
    .accessibilityAddTraits(.updatesFrequently)
    .accessibilityIdentifier("pitch.ruler")
  }

  /// VoiceOver reads the deviation the dial shows; the screen itself stays free of numbers.
  private var accessibilityValue: String {
    guard !isFaded else { return "소리 없음" }
    let rounded = Int(cents.rounded())
    if rounded == 0 { return "\(noteName), 0센트" }
    return "\(noteName), \(abs(rounded))센트 \(rounded > 0 ? "높음" : "낮음")"
  }
}

/// Points down at the center of the dial.
private struct PointerTriangle: Shape {
  func path(in rect: CGRect) -> Path {
    Path { path in
      path.move(to: CGPoint(x: rect.minX, y: rect.minY))
      path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
      path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
      path.closeSubpath()
    }
  }
}
