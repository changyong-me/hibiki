import HibikiCore
import UIKit

/// Paints one octave of the keyboard.
final class PianoOctaveView: UIView {
  let keys: [PianoKey]
  var pressed: Set<Int> = [] {
    didSet { if pressed != oldValue { setNeedsDisplay() } }
  }
  /// Key frames in the coordinate space of the whole keyboard.
  private let frameForKey: (PianoKey) -> CGRect

  init(keys: [PianoKey], frameForKey: @escaping (PianoKey) -> CGRect) {
    self.keys = keys
    self.frameForKey = frameForKey
    super.init(frame: .zero)
    isOpaque = false
    backgroundColor = .clear
    isUserInteractionEnabled = false
    contentMode = .redraw
    registerForTraitChanges([
      UITraitPreferredContentSizeCategory.self, UITraitUserInterfaceStyle.self,
    ]) { (view: PianoOctaveView, _: UITraitCollection) in
      view.setNeedsDisplay()
    }
  }

  required init?(coder: NSCoder) { nil }

  private func rect(for key: PianoKey) -> CGRect { frameForKey(key) }

  override func draw(_ rect: CGRect) {
    guard let context = UIGraphicsGetCurrentContext() else { return }
    context.translateBy(x: -frame.minX, y: 0)
    let dark = traitCollection.userInterfaceStyle == .dark
    for key in keys where !key.isBlack {
      drawWhiteKey(key, dark: dark)
    }
    for key in keys where key.isBlack {
      drawBlackKey(key)
    }
  }

  private func drawWhiteKey(_ key: PianoKey, dark: Bool) {
    let isPressed = pressed.contains(key.midi)
    let hairline = 1 / max(1, traitCollection.displayScale)
    let face = rect(for: key).insetBy(dx: hairline / 2, dy: hairline / 2)
    let surface = UIBezierPath(
      roundedRect: face, byRoundingCorners: [.bottomLeft, .bottomRight],
      cornerRadii: CGSize(width: 5, height: 5))
    UIColor(white: dark ? 0.9 : 1, alpha: 1).setFill()
    surface.fill()
    if isPressed {
      Theme.accentUIColor.withAlphaComponent(0.25).setFill()
      surface.fill()
    }
    UIColor.opaqueSeparator.setStroke()
    surface.lineWidth = hairline
    surface.stroke()

    let isC = key.midi.isMultiple(of: 12)
    let label = isC ? key.label : String(key.label.prefix(1))
    let attributes: [NSAttributedString.Key: Any] = [
      .font: labelFont(weight: isC ? .semibold : .regular),
      .foregroundColor: isPressed
        ? Theme.accentUIColor : UIColor(white: isC ? 0.25 : 0.6, alpha: 1),
    ]
    let text = label as NSString
    let textSize = text.size(withAttributes: attributes)
    text.draw(
      at: CGPoint(x: face.midX - textSize.width / 2, y: face.maxY - textSize.height - 12),
      withAttributes: attributes)
  }

  private func drawBlackKey(_ key: PianoKey) {
    let surface = UIBezierPath(
      roundedRect: rect(for: key), byRoundingCorners: [.bottomLeft, .bottomRight],
      cornerRadii: CGSize(width: 4, height: 4))
    UIColor(white: 0.12, alpha: 1).setFill()
    surface.fill()
    if pressed.contains(key.midi) {
      Theme.accentUIColor.withAlphaComponent(0.6).setFill()
      surface.fill()
    }
  }

  private func labelFont(weight: UIFont.Weight) -> UIFont {
    let base = UIFont.preferredFont(forTextStyle: .footnote, compatibleWith: traitCollection)
    let descriptor = base.fontDescriptor.addingAttributes([
      .traits: [UIFontDescriptor.TraitKey.weight: weight]
    ])
    return UIFont(descriptor: descriptor, size: base.pointSize)
  }
}
