#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

update_toolchain=false
if [[ $# -eq 1 && $1 == --update-toolchain ]]; then
  update_toolchain=true
elif [[ $# -ne 0 ]]; then
  echo 'Usage: scripts/check.sh [--update-toolchain]' >&2
  exit 2
fi

source scripts/tool-versions.env
xcode_actual="$(xcodebuild -version)"
swift_actual="$(swift --version 2>&1)"

toolchain_error() {
  printf 'Expected:\nXcode %s\nBuild version %s\nApple Swift version %s\nActual:\n%s\n%s\n%s\n' \
    "$XCODE_VERSION" "$XCODE_BUILD" "$SWIFT_VERSION" "$xcode_actual" "$swift_actual" "$1" >&2
  exit 1
}

version='[0-9]+\.[0-9]+(\.[0-9]+)?'
xcode_pattern="^Xcode ($version)"$'\n''Build version ([0-9]+[A-Z][0-9]+[a-z]?)$'
swift_pattern="(^|[[:space:]])Apple Swift version ($version)([[:space:]]|$)"
[[ $xcode_actual =~ $xcode_pattern ]] || toolchain_error 'Invalid Xcode version or build.'
xcode_version=${BASH_REMATCH[1]}
xcode_build=${BASH_REMATCH[3]}
[[ $swift_actual =~ $swift_pattern ]] || toolchain_error 'Invalid Apple Swift version.'
swift_version=${BASH_REMATCH[2]}

if ! "$update_toolchain" && [[ $xcode_version != "$XCODE_VERSION" ||
  $xcode_build != "$XCODE_BUILD" || $swift_version != "$SWIFT_VERSION" ]]; then
  toolchain_error 'To test and pin the installed toolchain, run scripts/check.sh --update-toolchain.'
fi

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

if "$update_toolchain"; then
  tmp="$(mktemp scripts/tool-versions.env.XXXXXX)"
  trap 'rm -f "$tmp"' EXIT
  printf 'XCODE_VERSION=%s\nXCODE_BUILD=%s\nSWIFT_VERSION=%s\n' \
    "$xcode_version" "$xcode_build" "$swift_version" > "$tmp"
  chmod 644 "$tmp"
  mv "$tmp" scripts/tool-versions.env
fi
