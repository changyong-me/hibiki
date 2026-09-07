#if canImport(UIKit) && canImport(Hibiki)
  import Testing
  import UIKit

  @testable import Hibiki

  @MainActor
  @Suite(.serialized)
  struct PitchRulerTests {
    @Test func movingRulerDrawsAtTheDisplayRefreshRate() async throws {
      let (window, ruler) = try makeRuler()
      defer { window.isHidden = true }
      let began = CACurrentMediaTime()
      while CACurrentMediaTime() - began < 1.2 {
        ruler.setPosition(69 + 4 * sin((CACurrentMediaTime() - began) * 2), animated: true)
        try await Task.sleep(for: .milliseconds(11))
      }
      let frames = ruler.frames.filter { $0 > began + 0.3 }
      let intervals = zip(frames, frames.dropFirst()).map { $1 - $0 }.sorted()
      try #require(intervals.count > 20)
      let maximum = try #require(window.windowScene?.screen.maximumFramesPerSecond)
      let rate = ProcessInfo.processInfo.isLowPowerModeEnabled ? min(60, maximum) : maximum
      // A 120 Hz device must actually draw above 60 Hz; checking the requested rate is insufficient.
      #expect(intervals[intervals.count / 2] < 1.5 / Double(rate))
    }

    @Test func reducedMotionAndDetachmentStopMovement() async throws {
      let (window, ruler) = try makeRuler()
      defer { window.isHidden = true }
      ruler.setPosition(73, animated: true)
      try await Task.sleep(for: .milliseconds(15))
      ruler.setPosition(65, animated: false)
      #expect(ruler.position == 65)
      try await Task.sleep(for: .milliseconds(80))
      #expect(ruler.position == 65)
      let count = ruler.frames.count
      try await Task.sleep(for: .milliseconds(80))
      #expect(ruler.frames.count == count)

      ruler.setPosition(77, animated: true)
      ruler.removeFromSuperview()
      let detachedPosition = ruler.position
      try await Task.sleep(for: .milliseconds(80))
      #expect(ruler.position == detachedPosition)
    }

    @Test func fixedTargetSettlesWithoutOvershooting() async throws {
      let (window, ruler) = try makeRuler()
      defer { window.isHidden = true }
      ruler.setPosition(73, animated: true)
      try await Task.sleep(for: .milliseconds(350))
      #expect(abs(ruler.position - 73) < 0.0001)
      #expect(ruler.positions.allSatisfy { (69...73).contains($0) })
      let count = ruler.frames.count
      try await Task.sleep(for: .milliseconds(80))
      #expect(ruler.frames.count == count)
    }

    private func makeRuler() throws -> (UIWindow, RecordingRuler) {
      let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
      let window = UIWindow(windowScene: scene)
      let controller = UIViewController()
      window.rootViewController = controller
      let ruler = RecordingRuler(position: 69)
      ruler.frame = CGRect(x: 24, y: 200, width: 320, height: 64)
      controller.view.addSubview(ruler)
      window.isHidden = false
      return (window, ruler)
    }
  }

  @MainActor
  private final class RecordingRuler: PitchRulerCanvas {
    var frames: [CFTimeInterval] = []
    var positions: [Double] = []

    override func draw(_ rect: CGRect) {
      super.draw(rect)
      frames.append(CACurrentMediaTime())
      positions.append(position)
    }
  }
#endif
