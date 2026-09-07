import HibikiCore
import SwiftUI
import UIKit

struct KeyboardView: View {
  let controller: AppController

  var body: some View {
    NavigationStack {
      VStack(spacing: 24) {
        Text(
          controller.keyboard.keys.filter { controller.keyboard.pressedNotes.contains($0.midi) }
            .map(\.label).joined(separator: " · ").isEmpty
            ? "—"
            : controller.keyboard.keys.filter { controller.keyboard.pressedNotes.contains($0.midi) }
              .map(\.label).joined(separator: " · ")
        )
        .font(.title2)
        .accessibilityIdentifier("keyboard.notes")
        Text("A4 = 440 Hz")
          .font(.subheadline.monospacedDigit())
          .foregroundStyle(.secondary)
        PianoSurface(controller: controller)
          .frame(maxHeight: 320)
          .accessibilityIdentifier("keyboard.keys")
        Slider(
          value: Binding(
            get: { controller.keyboard.scrollPosition },
            set: { controller.scrollKeyboard(to: $0) }), in: 0...1
        ) { Text("음역") }
        .accessibilityIdentifier("keyboard.scroll")
        HStack {
          ForEach(0..<5) { octave in
            Text("\(octave)옥").frame(maxWidth: .infinity)
          }
        }
        .font(.caption)
        if let error = controller.keyboard.errorMessage {
          Text(error).foregroundStyle(.red).accessibilityIdentifier("keyboard.error")
        }
      }
      .padding()
      .navigationTitle("건반")
    }
  }
}

private struct PianoSurface: UIViewRepresentable {
  let controller: AppController

  func makeUIView(context: Context) -> PianoTouchView {
    PianoTouchView(controller: controller)
  }

  func updateUIView(_ view: PianoTouchView, context: Context) {
    view.position = controller.keyboard.scrollPosition
    view.pressed = controller.keyboard.pressedNotes
    view.setNeedsLayout()
    view.setNeedsDisplay()
  }
}

private final class PianoTouchView: UIView {
  let controller: AppController
  var position = 0.5
  var pressed: Set<Int> = []
  private var touches: [ObjectIdentifier: Int] = [:]
  private static var nextTouch = 0
  private let whiteWidth: CGFloat = 48

  init(controller: AppController) {
    self.controller = controller
    super.init(frame: .zero)
    isMultipleTouchEnabled = true
    clipsToBounds = true
    backgroundColor = .systemBackground
  }

  required init?(coder: NSCoder) { nil }

  private var offset: CGFloat { max(0, 35 * whiteWidth - bounds.width) * position }

  private func rect(for key: PianoKey) -> CGRect {
    let precedingWhites = controller.keyboard.keys.prefix { $0.midi < key.midi }
      .filter { !$0.isBlack }.count
    return CGRect(
      x: CGFloat(precedingWhites) * whiteWidth - offset - (key.isBlack ? 15 : 0), y: 0,
      width: key.isBlack ? 30 : whiteWidth,
      height: key.isBlack ? bounds.height * 0.62 : bounds.height)
  }

  override func draw(_ rect: CGRect) {
    let keys = controller.keyboard.keys
    for key in keys.filter({ !$0.isBlack }) + keys.filter({ $0.isBlack }) {
      let frame = self.rect(for: key).insetBy(dx: 1, dy: 1)
      let color: UIColor =
        pressed.contains(key.midi) ? .systemBlue : (key.isBlack ? .black : .white)
      color.setFill()
      UIBezierPath(roundedRect: frame, cornerRadius: 5).fill()
      UIColor.gray.setStroke()
      UIBezierPath(roundedRect: frame, cornerRadius: 5).stroke()
      if !key.isBlack {
        let label =
          key.midi.isMultiple(of: 12) ? key.label : String(key.label.split(separator: " ").last!)
        let attributes: [NSAttributedString.Key: Any] = [
          .font: UIFont.systemFont(ofSize: 11), .foregroundColor: UIColor.darkGray,
        ]
        let size = (label as NSString).size(withAttributes: attributes)
        (label as NSString).draw(
          at: CGPoint(x: frame.midX - size.width / 2, y: frame.maxY - 28),
          withAttributes: attributes)
      }
    }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    accessibilityElements = controller.keyboard.keys.compactMap { key -> UIAccessibilityElement? in
      let frame = rect(for: key).intersection(bounds)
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

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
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

  // Moving a held finger does not scroll or start another note.
  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
    for touch in touches {
      if let token = self.touches.removeValue(forKey: ObjectIdentifier(touch)) {
        controller.releaseKey(touch: token)
      }
    }
  }

  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
    touchesEnded(touches, with: event)
  }
}

private final class PianoAccessibilityKey: UIAccessibilityElement {
  var activate: (() -> Void)?
  override func accessibilityActivate() -> Bool {
    activate?()
    return true
  }
}
