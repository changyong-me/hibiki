#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tool-versions.env
xcode_expected="Xcode $XCODE_VERSION"$'\n'"Build version $XCODE_BUILD"
xcode_actual="$(xcodebuild -version)"
[[ "$xcode_actual" == "$xcode_expected" ]] || {
  printf 'Expected:\n%s\nActual:\n%s\n' "$xcode_expected" "$xcode_actual" >&2
  exit 1
}
swift_actual="$(swift --version 2>&1)"
[[ "$swift_actual" == *"Apple Swift version $SWIFT_VERSION "* ]] || {
  printf 'Expected: Apple Swift version %s\nActual: %s\n' "$SWIFT_VERSION" "$swift_actual" >&2
  exit 1
}
destination="${HIBIKI_TEST_DESTINATION:-platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2}"
xcrun swift-format lint --strict --recursive Package.swift Hibiki HibikiTests HibikiUITests \
  Packages/HibikiCore/Package.swift Packages/HibikiCore/Sources Packages/HibikiCore/Tests
swift package plugin --allow-writing-to-package-directory swiftlint lint --strict
(cd Packages/HibikiCore && xcodebuild -scheme HibikiCore -destination "$destination" \
  -derivedDataPath ../../DerivedData/HibikiCore -parallel-testing-enabled NO \
  CODE_SIGNING_ALLOWED=NO test)
xcodebuild -project Hibiki.xcodeproj -scheme Hibiki -destination "$destination" \
  -derivedDataPath DerivedData -parallel-testing-enabled NO \
  CODE_SIGNING_ALLOWED=NO test
