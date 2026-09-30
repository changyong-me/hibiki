// swift-tools-version: 6.3
import PackageDescription

// Pins SwiftLint: swift package plugin --allow-writing-to-package-directory swiftlint lint --strict
let package = Package(
  name: "HibikiTools",
  dependencies: [
    .package(url: "https://github.com/SimplyDanny/SwiftLintPlugins", exact: "0.65.1")
  ]
)
