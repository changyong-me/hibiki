import HibikiCore
import SwiftUI

struct MetronomeView: View {
  let controller: AppController
  @Environment(\.verticalSizeClass) private var verticalSizeClass
  @State private var isEditingBPM = false
  @State private var bpmEntry = ""
  @FocusState private var bpmFieldFocused: Bool

  var body: some View {
    Group {
      if verticalSizeClass == .compact {
        HStack(spacing: 40) {
          VStack(spacing: 32) {
            beats
            tempo
          }
          controls
        }
      } else {
        VStack(spacing: 56) {
          VStack(spacing: 36) {
            beats
            tempo
          }
          controls
        }
      }
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 16)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    // Tapping outside the tempo while it is being typed applies it.
    .contentShape(.rect)
    .simultaneousGesture(TapGesture().onEnded { bpmFieldFocused = false })
    .ignoresSafeArea(.keyboard)
  }

  /// One dot per click; the current click is lit.
  private var beats: some View {
    let meter = controller.metronome.meter
    let position = controller.metronome.position
    return HStack(spacing: 14) {
      ForEach(0..<meter.positions, id: \.self) { index in
        Circle()
          .fill(
            position == index
              ? AnyShapeStyle(Theme.accent)
              : AnyShapeStyle(.quaternary)
          )
          .frame(width: 12, height: 12)
          .accessibilityIdentifier("metronome.position.\(index + 1)")
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("현재 위치")
    .accessibilityValue(position.map { String($0 + 1) } ?? "정지")
    .accessibilityIdentifier("metronome.position")
  }

  private var tempo: some View {
    let bpm = controller.metronome.bpm
    return HeroReading { size in
      if isEditingBPM {
        // The current tempo shows as the placeholder, so typing starts a new value.
        TextField("\(bpm)", text: $bpmEntry)
          .font(.system(size: size, weight: .medium))
          .monospacedDigit()
          .multilineTextAlignment(.center)
          .keyboardType(.numberPad)
          .focused($bpmFieldFocused)
          .onAppear { bpmFieldFocused = true }
          .onChange(of: bpmEntry) { _, text in
            let digits = String(text.filter(\.isNumber).prefix(3))
            if digits != text { bpmEntry = digits }
          }
      } else {
        Text("\(bpm)")
          .font(.system(size: size, weight: .medium))
          .monospacedDigit()
          .contentTransition(.numericText(value: Double(bpm)))
          .lineLimit(1)
          .minimumScaleFactor(0.5)
          .accessibilityIdentifier("metronome.bpm")
          .accessibilityHint("BPM 입력")
      }
    } caption: {
      // The number pad has no return key, so typing ends here or with a tap outside.
      if isEditingBPM {
        Button("완료") { bpmFieldFocused = false }
          .foregroundStyle(Theme.accent)
      } else {
        Text("BPM")
      }
    }
    .frame(maxWidth: .infinity)
    .contentShape(.rect)
    .onTapGesture { if !isEditingBPM { beginBPMEntry() } }
    .animation(.snappy(duration: 0.2), value: bpm)
    .onChange(of: bpmFieldFocused) { _, focused in
      if !focused { commitBPMEntry() }
    }
  }

  private var controls: some View {
    VStack(spacing: 20) {
      HStack(spacing: 12) {
        tempoButton("minus", delta: -1, identifier: "metronome.decrease")
        slider
        tempoButton("plus", delta: 1, identifier: "metronome.increase")
      }
      meterPicker
      toggle
      // Below the button, so the note never sits on its accent fill.
      if let error = controller.metronome.errorMessage {
        ErrorNote(message: error, identifier: "metronome.error")
      }
    }
  }

  private var slider: some View {
    Slider(
      value: Binding(
        get: { Double(controller.metronome.bpm) },
        set: { _ = controller.setMetronomeBPM(String(Int($0.rounded()))) }),
      in: 40...200
    ) {
      Text("BPM")
    }
    .accessibilityValue("\(controller.metronome.bpm) BPM")
    .accessibilityIdentifier("metronome.tempo")
  }

  private var meterPicker: some View {
    Picker(
      "박자표",
      selection: Binding(
        get: { controller.metronome.meter }, set: { controller.setMetronomeMeter($0) })
    ) {
      ForEach(Meter.allCases, id: \.self) { meter in
        // The number of clicks in a bar, matching the dots above.
        Text("\(meter.positions)").tag(meter)
      }
    }
    .pickerStyle(.segmented)
    .controlSize(.large)
    .sensoryFeedback(.selection, trigger: controller.metronome.meter)
    .accessibilityIdentifier("metronome.meter")
  }

  private var toggle: some View {
    let isPlaying = controller.metronome.isPlaying
    return Button {
      if isPlaying {
        controller.stopMetronome()
      } else {
        controller.startMetronome()
      }
    } label: {
      Label(isPlaying ? "정지" : "시작", systemImage: isPlaying ? "stop.fill" : "play.fill")
        .font(.headline)
        // The symbol morphs at triple speed; the title cross-fades alongside it.
        .contentTransition(.symbolEffect(.replace, options: .speed(3)))
        .animation(.easeInOut(duration: 0.25), value: isPlaying)
        .frame(maxWidth: .infinity)
    }
    .buttonStyle(.glassProminent)
    .buttonBorderShape(.capsule)
    .controlSize(.extraLarge)
    .sensoryFeedback(.impact(weight: .medium), trigger: isPlaying)
    .accessibilityIdentifier("metronome.toggle")
  }

  private func tempoButton(_ symbol: String, delta: Int, identifier: String) -> some View {
    Button {
      controller.adjustMetronomeBPM(by: delta)
    } label: {
      Image(systemName: symbol)
        .font(.title3.weight(.medium))
        .foregroundStyle(.primary)
        .frame(width: 44, height: 44)
        // The whole circle takes touches, not only the glyph's strokes.
        .contentShape(.circle)
    }
    .buttonStyle(.plain)
    .glassEffect(.regular.interactive(), in: .circle)
    .buttonRepeatBehavior(.enabled)
    .disabled(delta < 0 ? controller.metronome.bpm <= 40 : controller.metronome.bpm >= 200)
    .accessibilityLabel(delta < 0 ? "BPM 낮추기" : "BPM 높이기")
    .accessibilityIdentifier(identifier)
  }

  private func beginBPMEntry() {
    bpmEntry = ""
    isEditingBPM = true
  }

  private func commitBPMEntry() {
    guard isEditingBPM else { return }
    isEditingBPM = false
    // An empty entry keeps the tempo; values outside the range settle on its nearest end.
    guard let value = Int(bpmEntry) else { return }
    _ = controller.setMetronomeBPM(String(min(200, max(40, value))))
  }
}
