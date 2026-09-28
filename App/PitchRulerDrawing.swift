import HibikiCore
import SwiftUI

struct PitchRulerDrawing: UIViewRepresentable {
  let position: Double
  let noteSpacing: CGFloat
  let animated: Bool

  func makeUIView(context: Context) -> PitchRulerCanvas {
    PitchRulerCanvas(position: position)
  }

  func updateUIView(_ view: PitchRulerCanvas, context: Context) {
    view.noteSpacing = noteSpacing
    view.setPosition(position, animated: animated)
  }

  func sizeThatFits(_ proposal: ProposedViewSize, uiView: PitchRulerCanvas, context: Context)
    -> CGSize?
  {
    let width = proposal.width ?? 0
    return CGSize(
      width: width,
      height: PitchRulerCanvas.tickAreaHeight + PitchRulerCanvas.labelGap + uiView.font.lineHeight
        + PitchRulerCanvas.sag(forWidth: width))
  }

  static func dismantleUIView(_ view: PitchRulerCanvas, coordinator: ()) {
    view.stopAnimating()
  }
}

@MainActor
class PitchRulerCanvas: UIView {
  static let tickAreaHeight: CGFloat = 28
  static let labelGap: CGFloat = 10
  /// The dial's radius as a multiple of its width; a larger value is flatter.
  static let curvature: CGFloat = 1.5

  /// How far the ends of the dial fall below its center.
  static func sag(forWidth width: CGFloat) -> CGFloat {
    let radius = width * curvature
    guard radius > 0 else { return 0 }
    return radius * (1 - cos(asin(width / 2 / radius)))
  }

  var noteSpacing: CGFloat = 80 {
    didSet { if noteSpacing != oldValue { setNeedsDisplay() } }
  }
  var font: UIFont {
    let base = UIFont.preferredFont(forTextStyle: .callout, compatibleWith: traitCollection)
    return UIFont(
      descriptor: base.fontDescriptor.addingAttributes([
        .traits: [UIFontDescriptor.TraitKey.weight: UIFont.Weight.regular]
      ]), size: base.pointSize)
  }
  private(set) var position: Double
  private var target: Double
  private var velocity: Double = 0
  private var displayLink: CADisplayLink?
  private var lastFrame: CFTimeInterval?

  init(position: Double) {
    self.position = position
    target = position
    super.init(frame: .zero)
    isOpaque = false
    isUserInteractionEnabled = false
    contentMode = .redraw
    registerForTraitChanges([
      UITraitPreferredContentSizeCategory.self, UITraitUserInterfaceStyle.self,
    ]) {
      (view: PitchRulerCanvas, _: UITraitCollection) in
      view.invalidateIntrinsicContentSize()
      view.setNeedsDisplay()
    }
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  func setPosition(_ value: Double, animated: Bool) {
    target = value
    guard animated, window != nil else {
      stopAnimating()
      position = value
      velocity = 0
      setNeedsDisplay()
      return
    }
    guard abs(target - position) > 0.0001 || abs(velocity) > 0.001 else { return }
    guard displayLink == nil, let screen = window?.windowScene?.screen else { return }
    let link = CADisplayLink(
      target: FrameTarget(view: self), selector: #selector(FrameTarget.tick(_:)))
    let maximum = Float(screen.maximumFramesPerSecond)
    link.preferredFrameRateRange = CAFrameRateRange(
      minimum: min(80, maximum), maximum: maximum, preferred: maximum)
    lastFrame = CACurrentMediaTime()
    displayLink = link
    link.add(to: .main, forMode: .common)
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    if window == nil { stopAnimating() }
  }

  func stopAnimating() {
    displayLink?.invalidate()
    displayLink = nil
    lastFrame = nil
    velocity = 0
  }

  fileprivate func advance(_ link: CADisplayLink) {
    let time = link.targetTimestamp
    let elapsed = max(0, time - (lastFrame ?? time))
    lastFrame = time
    // Critically damped motion preserves velocity when a new measurement arrives.
    // A stationary target is 95% reached in 95 ms, independent of display refresh rate.
    let omega = 50.0
    let offset = position - target
    let coefficient = velocity + omega * offset
    let decay = exp(-omega * elapsed)
    position = target + (offset + coefficient * elapsed) * decay
    velocity = (velocity - omega * coefficient * elapsed) * decay
    if abs(target - position) < 0.0001, abs(velocity) < 0.001 {
      position = target
      velocity = 0
      stopAnimating()
    }
    setNeedsDisplay()
  }

  override func draw(_ rect: CGRect) {
    guard let context = UIGraphicsGetCurrentContext() else { return }
    // The dial is an arc whose top touches the view's top edge. Distance along the arc keeps
    // the note spacing, so the dial turns like a wheel as the pitch moves.
    let radius = bounds.width * Self.curvature
    guard radius > 0 else { return }
    let halfSpan = Double(radius * asin(min(1, bounds.width / 2 / radius)) / noteSpacing)
    let first = Int(floor(position - halfSpan)) - 1
    let last = Int(ceil(position + halfSpan)) + 1
    let font = font
    func turn(to value: Double, _ body: () -> Void) {
      context.saveGState()
      context.translateBy(x: bounds.midX, y: radius)
      context.rotate(by: (value - position) * noteSpacing / radius)
      body()
      context.restoreGState()
    }
    // One tick every 20 cents hangs from the rim, as thin and even as the original ruler.
    context.setFillColor(UIColor.secondaryLabel.cgColor)
    for tick in (first * 5)...(last * 5) {
      let major = tick.isMultiple(of: 5)
      let width: CGFloat = major ? 2 : 1
      let height: CGFloat = major ? Self.tickAreaHeight : 16
      turn(to: Double(tick) / 5) {
        context.fill(CGRect(x: -width / 2, y: -radius, width: width, height: height))
      }
    }
    for midi in first...last {
      let attributes: [NSAttributedString.Key: Any] = [
        .font: font, .foregroundColor: UIColor.secondaryLabel,
      ]
      let text = PitchMonitor.noteName(for: midi) as NSString
      let size = text.size(withAttributes: attributes)
      turn(to: Double(midi)) {
        text.draw(
          at: CGPoint(x: -size.width / 2, y: -radius + Self.tickAreaHeight + Self.labelGap),
          withAttributes: attributes)
      }
    }
  }
}

@MainActor
private final class FrameTarget: NSObject {
  weak var view: PitchRulerCanvas?
  init(view: PitchRulerCanvas) { self.view = view }

  @objc func tick(_ link: CADisplayLink) {
    guard let view else {
      link.invalidate()
      return
    }
    view.advance(link)
  }
}
