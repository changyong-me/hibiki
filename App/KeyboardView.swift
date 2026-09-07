import HibikiCore
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

struct KeyboardView: View {
  let controller: AppController

  var body: some View {
    VStack(spacing: 24) {
      PianoSurface(controller: controller)
        .frame(maxHeight: 220)
        .accessibilityIdentifier("keyboard.keys")
      if let error = controller.keyboard.errorMessage {
        Text(error).foregroundStyle(.red).accessibilityIdentifier("keyboard.error")
          .padding(.horizontal)
      }
    }
    .padding(.vertical)
  }
}

private struct PianoSurface: UIViewRepresentable {
  let controller: AppController

  func makeUIView(context: Context) -> PianoScrollView {
    PianoScrollView(controller: controller)
  }

  func updateUIView(_ view: PianoScrollView, context: Context) {
    guard view.piano.pressed != controller.keyboard.pressedNotes else { return }
    view.piano.pressed = controller.keyboard.pressedNotes
    view.piano.setNeedsLayout()
    view.piano.setNeedsDisplay()
  }
}

private final class PianoScrollView: UIScrollView, UIScrollViewDelegate {
  let controller: AppController
  let piano: PianoTouchView
  private var previousSize = CGSize.zero
  private var isUpdatingLayout = false

  init(controller: AppController) {
    self.controller = controller
    piano = PianoTouchView(controller: controller)
    super.init(frame: .zero)
    delegate = self
    showsHorizontalScrollIndicator = false
    showsVerticalScrollIndicator = false
    contentInsetAdjustmentBehavior = .never
    delaysContentTouches = false
    canCancelContentTouches = true
    addSubview(piano)
  }

  required init?(coder: NSCoder) { nil }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard bounds.width > 0, bounds.height > 0 else { return }
    let width = CGFloat(controller.keyboard.keys.filter { !$0.isBlack }.count) * piano.whiteWidth
    let size = CGSize(width: width, height: bounds.height)
    let needsPosition = size != contentSize || bounds.size != previousSize
    guard needsPosition else { return }
    let position = controller.keyboard.scrollPosition
    isUpdatingLayout = true
    piano.frame = CGRect(origin: .zero, size: size)
    contentSize = size
    previousSize = bounds.size
    contentOffset = CGPoint(x: max(0, width - bounds.width) * position, y: 0)
    isUpdatingLayout = false
    scrollViewDidScroll(self)
  }

  func scrollViewDidScroll(_ scrollView: UIScrollView) {
    guard !isUpdatingLayout else { return }
    let distance = contentSize.width - bounds.width
    guard distance > 0 else { return }
    let position = min(1, max(0, contentOffset.x / distance))
    controller.scrollKeyboard(to: position)
    accessibilityValue = "\(Int((position * 100).rounded()))%"
    piano.updateAccessibilityElements()
  }
}

private final class PianoTouchView: UIView {
  let controller: AppController
  var pressed: Set<Int> = []
  private var touches: [ObjectIdentifier: Int] = [:]
  private static var nextTouch = 0
  var whiteWidth: CGFloat {
    UIFontMetrics(forTextStyle: .caption2).scaledValue(for: 44, compatibleWith: traitCollection)
  }

  init(controller: AppController) {
    self.controller = controller
    super.init(frame: .zero)
    isOpaque = false
    backgroundColor = .clear
    isMultipleTouchEnabled = true
    clipsToBounds = true
    let touchGesture = PianoTouchGestureRecognizer()
    touchGesture.cancelsTouchesInView = false
    addGestureRecognizer(touchGesture)
    registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) {
      (view: PianoTouchView, _: UITraitCollection) in
      view.setNeedsLayout()
      view.setNeedsDisplay()
      view.superview?.setNeedsLayout()
    }
  }

  required init?(coder: NSCoder) { nil }

  private func rect(for key: PianoKey) -> CGRect {
    let blackWidth = whiteWidth * (30.0 / 44.0)
    let precedingWhites = controller.keyboard.keys.prefix { $0.midi < key.midi }
      .filter { !$0.isBlack }.count
    return CGRect(
      x: CGFloat(precedingWhites) * whiteWidth - (key.isBlack ? blackWidth / 2 : 0), y: 0,
      width: key.isBlack ? blackWidth : whiteWidth,
      height: key.isBlack ? bounds.height * 0.62 : bounds.height)
  }

  override func draw(_ rect: CGRect) {
    guard let context = UIGraphicsGetCurrentContext() else { return }
    let keys = controller.keyboard.keys
    for key in keys.filter({ !$0.isBlack }) + keys.filter({ $0.isBlack }) {
      let keyFrame = self.rect(for: key).insetBy(dx: 0, dy: 1)
      let isPressed = pressed.contains(key.midi)
      let shadowOffset: CGFloat = 4
      let travel: CGFloat = isPressed ? 3 : 0
      let restingFrame = CGRect(
        x: keyFrame.minX, y: keyFrame.minY,
        width: keyFrame.width, height: keyFrame.height - shadowOffset)
      let frame = restingFrame.offsetBy(dx: 0, dy: travel)

      let surface = UIBezierPath(
        roundedRect: frame, byRoundingCorners: [.bottomLeft, .bottomRight],
        cornerRadii: CGSize(width: 5, height: 5))
      context.saveGState()
      context.clip(
        to: CGRect(
          x: restingFrame.minX, y: restingFrame.maxY - 5,
          width: restingFrame.width, height: 5 + shadowOffset))
      UIColor.black.withAlphaComponent(key.isBlack ? 0.35 : 0.16).setFill()
      UIBezierPath(
        roundedRect: restingFrame.offsetBy(dx: 0, dy: shadowOffset),
        byRoundingCorners: [.bottomLeft, .bottomRight],
        cornerRadii: CGSize(width: 5, height: 5)
      ).fill()
      context.restoreGState()

      let surfaceBrightness: CGFloat =
        key.isBlack
        ? 0.16
        : (isPressed ? 0.94 : 1)
      UIColor(white: surfaceBrightness, alpha: 1).setFill()
      surface.fill()

      UIColor(white: key.isBlack ? 0.06 : 0.65, alpha: 1).setStroke()
      surface.lineWidth = 0.5
      surface.stroke()
      if !key.isBlack {
        let label = key.label
        let attributes: [NSAttributedString.Key: Any] = [
          .font: UIFont.preferredFont(forTextStyle: .footnote, compatibleWith: traitCollection),
          .foregroundColor: UIColor.darkGray,
        ]
        let size = (label as NSString).size(withAttributes: attributes)
        (label as NSString).draw(
          at: CGPoint(x: frame.midX - size.width / 2, y: frame.maxY - size.height - 12),
          withAttributes: attributes)
      }
    }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    updateAccessibilityElements()
  }

  func updateAccessibilityElements() {
    let visibleBounds = superview.map { convert($0.bounds, from: $0) } ?? bounds
    accessibilityElements = controller.keyboard.keys.compactMap { key -> UIAccessibilityElement? in
      let frame = rect(for: key).intersection(visibleBounds)
      guard !frame.isNull, frame.width > 10 else { return nil }
      let element = PianoAccessibilityKey(accessibilityContainer: self)
      element.accessibilityLabel = key.label
      element.accessibilityIdentifier = "keyboard.key.\(key.midi)"
      element.accessibilityTraits = .button
      element.accessibilityValue = pressed.contains(key.midi) ? "눌림" : "해제"
      // White key accessibility targets stay below black keys.
      let target =
        key.isBlack
        ? frame
        : CGRect(
          x: frame.minX, y: bounds.height * 0.65, width: frame.width, height: bounds.height * 0.35)
      element.accessibilityFrameInContainerSpace = target
      element.activate = { [weak self] in
        guard let self else { return }
        Self.nextTouch += 1
        let token = Self.nextTouch
        self.controller.pressKey(key.midi, touch: token)
        Task { @MainActor [weak self] in
          try? await Task.sleep(for: .milliseconds(300))
          self?.controller.releaseKey(touch: token)
        }
      }
      return element
    }
  }

  func beginTouches(_ touches: Set<UITouch>) {
    for touch in touches {
      let point = touch.location(in: self)
      let keys = controller.keyboard.keys
      let key = (keys.filter { $0.isBlack } + keys.filter { !$0.isBlack })
        .first { rect(for: $0).contains(point) }
      guard let key else { continue }
      Self.nextTouch += 1
      self.touches[ObjectIdentifier(touch)] = Self.nextTouch
      controller.pressKey(key.midi, touch: Self.nextTouch)
    }
  }

  func endTouches(_ touches: Set<UITouch>) {
    for touch in touches {
      if let token = self.touches.removeValue(forKey: ObjectIdentifier(touch)) {
        controller.releaseKey(touch: token)
      }
    }
  }

}

/// Tracks finger contact independently of the scroll view's pan gesture.
private final class PianoTouchGestureRecognizer: UIGestureRecognizer {
  private var activeTouches: Set<UITouch> = []

  override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
  override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool {
    false
  }

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
    activeTouches.formUnion(touches)
    (view as? PianoTouchView)?.beginTouches(touches)
    state = state == .possible ? .began : .changed
  }

  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
    state = .changed
  }

  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
    (view as? PianoTouchView)?.endTouches(touches)
    activeTouches.subtract(touches)
    state = activeTouches.isEmpty ? .ended : .changed
  }

  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
    (view as? PianoTouchView)?.endTouches(touches)
    activeTouches.subtract(touches)
    state = activeTouches.isEmpty ? .cancelled : .changed
  }

  override func reset() {
    (view as? PianoTouchView)?.endTouches(activeTouches)
    activeTouches.removeAll()
    super.reset()
  }
}

private final class PianoAccessibilityKey: UIAccessibilityElement {
  var activate: (() -> Void)?
  override func accessibilityActivate() -> Bool {
    activate?()
    return true
  }
}
