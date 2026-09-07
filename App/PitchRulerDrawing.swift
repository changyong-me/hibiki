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
    CGSize(width: proposal.width ?? 0, height: uiView.font.lineHeight + 12 + 32)
  }

  static func dismantleUIView(_ view: PitchRulerCanvas, coordinator: ()) {
    view.stopAnimating()
  }
}

@MainActor
class PitchRulerCanvas: UIView {
  var noteSpacing: CGFloat = 64 {
    didSet { if noteSpacing != oldValue { setNeedsDisplay() } }
  }
  var font: UIFont { .preferredFont(forTextStyle: .footnote, compatibleWith: traitCollection) }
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
    // A stationary target is 95% reached in 32 ms, independent of display refresh rate.
    let omega = 150.0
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
    let halfSpan = Double(bounds.width / (2 * noteSpacing))
    let first = Int(floor(position - halfSpan)) - 1
    let last = Int(ceil(position + halfSpan)) + 1
    let attributes: [NSAttributedString.Key: Any] = [
      .font: font, .foregroundColor: UIColor.secondaryLabel,
    ]
    for midi in first...last {
      let text = PitchMonitor.noteName(for: midi) as NSString
      let size = text.size(withAttributes: attributes)
      let centerX = bounds.midX + (Double(midi) - position) * noteSpacing
      text.draw(at: CGPoint(x: centerX - size.width / 2, y: 0), withAttributes: attributes)
    }
    context.setFillColor(UIColor.secondaryLabel.cgColor)
    for tick in (first * 5)...(last * 5) {
      let major = tick.isMultiple(of: 5)
      let width: CGFloat = major ? 2 : 1
      let height: CGFloat = major ? 32 : 18
      let centerX = bounds.midX + (Double(tick) / 5 - position) * noteSpacing
      context.fill(
        CGRect(x: centerX - width / 2, y: bounds.height - height, width: width, height: height))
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
