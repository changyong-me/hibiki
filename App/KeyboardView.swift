import HibikiCore
import SwiftUI
import UIKit.UIGestureRecognizerSubclass

struct KeyboardView: View {
  let controller: AppController
  @Environment(\.verticalSizeClass) private var verticalSizeClass
  @ScaledMetric(relativeTo: .caption2) private var whiteWidth: CGFloat = 44
  @State private var lastNotes: [Int] = []
  @State private var latestNote: Int?
  @State private var width: CGFloat = 0

  var body: some View {
    let compact = verticalSizeClass == .compact
    VStack(spacing: 32) {
      if !compact {
        ReferenceToneDisplay(
          notes: lastNotes, latest: latestNote,
          isSounding: !controller.keyboard.pressedNotes.isEmpty)
      }
      VStack(spacing: 16) {
        if let error = controller.keyboard.errorMessage {
          ErrorNote(message: error, identifier: "keyboard.error").padding(.horizontal)
        }
        KeyboardOverview(
          keyboard: controller.keyboard,
          visibleFraction: width / (CGFloat(Self.whiteKeyCount) * whiteWidth)
        ) { controller.scrollKeyboard(to: $0) }
        // Keeps its upright proportions, and stops growing in landscape so it stays secondary.
        .aspectRatio(362 / 30, contentMode: .fit)
        .frame(maxWidth: 480)
        .padding(.horizontal, 20)
        PianoSurface(controller: controller)
          .frame(height: 200)
          .accessibilityIdentifier("keyboard.keys")
          .onGeometryChange(for: CGFloat.self) {
            $0.size.width
          } action: {
            width = $0
          }
      }
    }
    .padding(.vertical, compact ? 12 : 16)
    .frame(maxHeight: .infinity)
    .onChange(of: controller.keyboard.pressedNotes) { old, notes in
      if let added = notes.subtracting(old).max() { latestNote = added }
      if !notes.isEmpty { lastNotes = notes.sorted() }
    }
  }

  private static let whiteKeyCount = (36...95).filter { ![1, 3, 6, 8, 10].contains($0 % 12) }.count
}

private struct PianoSurface: UIViewRepresentable {
  let controller: AppController

  func makeUIView(context: Context) -> PianoScrollView {
    PianoScrollView(controller: controller)
  }

  func updateUIView(_ view: PianoScrollView, context: Context) {
    view.follow(controller.keyboard.scrollPosition)
    let pressed = controller.keyboard.pressedNotes
    guard view.piano.pressed != pressed else { return }
    view.piano.pressed = pressed
    view.piano.setNeedsLayout()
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

  /// Moves to a position chosen outside the scroll view, such as the overview.
  func follow(_ position: Double) {
    guard !isTracking, !isDecelerating, !isUpdatingLayout else { return }
    let distance = contentSize.width - bounds.width
    guard distance > 0, abs(contentOffset.x / distance - position) > 0.0005 else { return }
    contentOffset = CGPoint(x: distance * position, y: 0)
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
  var pressed: Set<Int> = [] {
    didSet {
      for octave in octaves {
        octave.pressed = pressed.filter { note in octave.keys.contains { $0.midi == note } }
      }
    }
  }
  private var octaves: [PianoOctaveView] = []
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
    // Separate octaves keep a key press from repainting the whole range.
    let groups = Dictionary(grouping: controller.keyboard.keys) { $0.midi / 12 }
    octaves = groups.keys.sorted().map { octave in
      PianoOctaveView(keys: groups[octave] ?? []) { [weak self] key in
        self?.rect(for: key) ?? .zero
      }
    }
    octaves.forEach(addSubview)
    registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) {
      (view: PianoTouchView, _: UITraitCollection) in
      view.setNeedsLayout()
      view.superview?.setNeedsLayout()
    }
  }

  required init?(coder: NSCoder) { nil }

  private func rect(for key: PianoKey) -> CGRect {
    let blackWidth = whiteWidth * (32.0 / 44.0)
    let precedingWhites = controller.keyboard.keys.prefix { $0.midi < key.midi }
      .filter { !$0.isBlack }.count
    return CGRect(
      x: CGFloat(precedingWhites) * whiteWidth - (key.isBlack ? blackWidth / 2 : 0), y: 0,
      width: key.isBlack ? blackWidth : whiteWidth,
      height: key.isBlack ? bounds.height * 0.56 : bounds.height)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    for octave in octaves {
      octave.frame = octave.keys.filter { !$0.isBlack }.map(rect(for:))
        .reduce(CGRect.null) { $0.union($1) }
    }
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
