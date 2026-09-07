// swift-tools-version: 6.3
import PackageDescription

let package = Package(
  name: "HibikiCore",
  platforms: [.iOS("26.0"), .macOS("26.0")],
  products: [.library(name: "HibikiCore", targets: ["HibikiCore"])],
  targets: [
    .target(name: "HibikiCore"),
    .testTarget(name: "HibikiCoreTests", dependencies: ["HibikiCore"]),
  ],
  swiftLanguageModes: [.v6]
)
