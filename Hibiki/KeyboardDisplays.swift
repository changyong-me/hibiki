import HibikiCore
import SwiftUI

/// Shows the tone that is sounding, or the last one played.
///
/// The latest key is the reading; the other keys of a chord are listed beneath it.
/// Before any key is played, the display rests on the A4 tuning reference.
struct ReferenceToneDisplay: View {
  let notes: [Int]
  let latest: Int?
  let isSounding: Bool

  var body: some View {
    let note = latest ?? notes.last ?? 69
    HeroReading { size in
      NoteNameText(name: PitchMonitor.noteName(for: note), size: size)
        .contentTransition(.numericText())
    } caption: {
      Text(
        verbatim: notes.count > 1
          ? notes.map { PitchMonitor.noteName(for: $0) }.joined(separator: " · ")
          : String(format: "%.1f Hz", 440 * pow(2, Double(note - 69) / 12)))
    }
    .padding(.horizontal, 24)
    .opacity(isSounding ? 1 : 0.45)
    .animation(.smooth(duration: isSounding ? 0.08 : 0.6), value: isSounding)
    .animation(.snappy(duration: 0.2), value: note)
    .accessibilityElement(children: .combine)
  }
}

/// A miniature of the full range that shows and moves the visible keys.
struct KeyboardOverview: View {
  /// Read here so that scrolling updates only the overview.
  let keyboard: Keyboard
  let visibleFraction: CGFloat
  let scroll: (Double) -> Void
  @Environment(\.colorScheme) private var colorScheme
  @State private var overviewWidth: CGFloat = 0

  var body: some View {
    let keys = keyboard.keys
    let pressed = keyboard.pressedNotes
    let position = keyboard.scrollPosition
    // Keys keep their piano colors in both appearances.
    let ivory = colorScheme == .dark ? Color(white: 0.72) : Color(.systemGray5)
    let ebony = Color(white: 0.12)
    return Canvas { context, size in
      let whites = keys.filter { !$0.isBlack }
      let keyWidth = size.width / CGFloat(whites.count)
      let fraction = min(1, max(0, visibleFraction))
      let window = CGRect(
        x: (size.width - size.width * fraction) * position, y: 0,
        width: size.width * fraction, height: size.height)
      let keyHeight = size.height - 6
      for (index, key) in whites.enumerated() {
        let frame = CGRect(
          x: CGFloat(index) * keyWidth + 0.5, y: 3, width: keyWidth - 1, height: keyHeight)
        context.fill(
          Path(roundedRect: frame, cornerRadius: 1.5),
          with: pressed.contains(key.midi) ? .color(Theme.accent) : .color(ivory))
      }
      for key in keys where key.isBlack {
        let precedingWhites = whites.prefix { $0.midi < key.midi }.count
        let frame = CGRect(
          x: CGFloat(precedingWhites) * keyWidth - keyWidth * 0.365, y: 3,
          width: keyWidth * 0.73, height: keyHeight * 0.56)
        context.fill(
          Path(roundedRect: frame, cornerRadius: 1),
          with: pressed.contains(key.midi) ? .color(Theme.accent) : .color(ebony))
      }
      // Keys outside the visible range recede.
      var outside = Path(CGRect(origin: .zero, size: size))
      outside.addRect(window)
      context.fill(
        outside, with: .color(Color(.systemBackground).opacity(0.6)), style: FillStyle(eoFill: true)
      )
      context.stroke(
        Path(roundedRect: window.insetBy(dx: 0.75, dy: 0.75), cornerRadius: 5),
        with: .color(Theme.accent), lineWidth: 1.5)
    }
    .contentShape(.rect)
    .gesture(
      DragGesture(minimumDistance: 0).onChanged { value in
        let fraction = min(1, max(0, visibleFraction))
        guard fraction < 1, overviewWidth > 0 else { return }
        // Center the visible window on the finger.
        let start = value.location.x / overviewWidth - fraction / 2
        scroll(Double(min(1, max(0, start / (1 - fraction)))))
      }
    )
    .onGeometryChange(for: CGFloat.self) {
      $0.size.width
    } action: {
      overviewWidth = $0
    }
    .accessibilityElement()
    .accessibilityLabel("음역")
    .accessibilityValue("\(Int((position * 100).rounded()))%")
    .accessibilityAdjustableAction { direction in
      switch direction {
      case .increment: scroll(min(1, position + 0.1))
      case .decrement: scroll(max(0, position - 0.1))
      @unknown default: break
      }
    }
  }
}
