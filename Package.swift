// swift-tools-version: 6.3
import PackageDescription

let package = Package(
  name: "HibikiCore",
  platforms: [.iOS("26.0"), .macOS("26.0")],
  products: [.library(name: "HibikiCore", targets: ["HibikiCore"])],
  dependencies: [
    .package(url: "https://github.com/AudioKit/AudioKit", exact: "5.7.2"),
    .package(url: "https://github.com/AudioKit/SoundpipeAudioKit", exact: "5.7.4"),
    .package(url: "https://github.com/AudioKit/AudioKitEX", exact: "5.7.0"),
    .package(url: "https://github.com/SimplyDanny/SwiftLintPlugins", exact: "0.65.1"),
  ],
  targets: [
    .target(
      name: "HibikiCore",
      dependencies: [
        .product(name: "AudioKit", package: "AudioKit"),
        .product(name: "SoundpipeAudioKit", package: "SoundpipeAudioKit"),
      ],
      resources: [.process("Resources")]),
    .testTarget(name: "HibikiCoreTests", dependencies: ["HibikiCore"]),
  ],
  swiftLanguageModes: [.v6]
)
