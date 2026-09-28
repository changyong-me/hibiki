import SwiftUI
import UIKit

enum Theme {
  static let accent = Color(uiColor: accentUIColor)
  static let accentUIColor = UIColor.systemOrange
}

/// Sets a note name such as "C♯4" with a raised accidental and a smaller octave.
struct NoteNameText: View {
  let name: String
  let size: CGFloat

  var body: some View {
    let letter = String(name.prefix(1))
    let rest = name.dropFirst()
    let accidental = rest.hasPrefix("♯") ? "♯" : ""
    let octave = String(rest.dropFirst(accidental.count))
    let raised = Text(accidental)
      .font(.system(size: size * 0.46, weight: .medium))
      .baselineOffset(size * 0.36)
    let small = Text(octave)
      .font(.system(size: size * 0.4, weight: .regular))
      .foregroundStyle(.secondary)
    Text("\(letter)\(raised)\(small)")
      .font(.system(size: size, weight: .medium))
      .lineLimit(1)
      .minimumScaleFactor(0.5)
  }
}

/// The large reading at the center of each tool, with its caption.
///
/// The reading is held to the height of capital letters with its baseline on the bottom edge,
/// so every tool sets it at the same size and spacing whatever its accidental or digits.
struct HeroReading<Reading: View, Caption: View>: View {
  @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 104
  @ViewBuilder let reading: (_ size: CGFloat) -> Reading
  @ViewBuilder let caption: Caption

  var body: some View {
    VStack(spacing: 14) {
      reading(size)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .frame(
          height: size * 0.72, alignment: .init(horizontal: .center, vertical: .lastTextBaseline))
      caption
        .font(.body.weight(.medium).monospacedDigit())
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
    }
  }
}

extension View {
  /// Centers a symbol that stands in for a hero reading within the reading's height.
  func heroPlaceholder(size: CGFloat) -> some View {
    font(.system(size: size * 0.5, weight: .regular))
      .foregroundStyle(.tertiary)
      .alignmentGuide(.lastTextBaseline) { $0[VerticalAlignment.center] + size * 0.36 }
  }
}

struct ErrorNote: View {
  let message: String
  let identifier: String

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      Image(systemName: "exclamationmark.triangle.fill").accessibilityHidden(true)
      Text(message).accessibilityIdentifier(identifier)
    }
    .font(.footnote.weight(.medium))
    .foregroundStyle(.red)
    .multilineTextAlignment(.center)
  }
}
