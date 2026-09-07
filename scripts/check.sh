#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tool-versions.env
[[ "$(xcodebuild -version)" == "Xcode $XCODE_VERSION"$'\n'"Build version $XCODE_BUILD" ]]
swift --version | head -n 1 | grep -F "Apple Swift version $SWIFT_VERSION "
[[ "$(xcrun swift-format --version)" == "$SWIFT_FORMAT_VERSION" ]]
[[ "$(.tools/swiftlint-"$SWIFTLINT_VERSION"/swiftlint version)" == "$SWIFTLINT_VERSION" ]]
xcrun swift-format lint --strict --recursive Package.swift App Sources Tests UITests
.tools/swiftlint-"$SWIFTLINT_VERSION"/swiftlint lint --strict
swift build
swift test
xcodebuild -project Hibiki.xcodeproj -scheme Hibiki \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath DerivedData \
  CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Hibiki.xcodeproj -scheme Hibiki \
  -destination "${HIBIKI_TEST_DESTINATION:-platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5}" \
  -derivedDataPath DerivedData -parallel-testing-enabled NO \
  CODE_SIGNING_ALLOWED=NO test
