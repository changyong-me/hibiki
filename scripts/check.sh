#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tool-versions.env
[[ "$(xcodebuild -version)" == "Xcode $XCODE_VERSION"$'\n'"Build version $XCODE_BUILD" ]]
swift --version | head -n 1 | grep -F "Apple Swift version $SWIFT_VERSION "
destination="${HIBIKI_TEST_DESTINATION:-platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5}"
xcrun swift-format lint --strict --recursive Package.swift Hibiki HibikiTests HibikiUITests \
  Packages/HibikiCore/Package.swift Packages/HibikiCore/Sources Packages/HibikiCore/Tests
swift package plugin --allow-writing-to-package-directory swiftlint lint --strict
(cd Packages/HibikiCore && xcodebuild -scheme HibikiCore -destination "$destination" \
  -derivedDataPath ../../DerivedData/HibikiCore -parallel-testing-enabled NO \
  CODE_SIGNING_ALLOWED=NO test)
xcodebuild -project Hibiki.xcodeproj -scheme Hibiki -destination "$destination" \
  -derivedDataPath DerivedData -parallel-testing-enabled NO \
  CODE_SIGNING_ALLOWED=NO test
