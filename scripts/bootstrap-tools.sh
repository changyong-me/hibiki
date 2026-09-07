#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tool-versions.env
lint_dir=".tools/swiftlint-$SWIFTLINT_VERSION"
if [[ ! -x "$lint_dir/swiftlint" ]]; then
  mkdir -p "$lint_dir"
  curl --fail --location --retry 3 \
    "https://github.com/realm/SwiftLint/releases/download/$SWIFTLINT_VERSION/portable_swiftlint.zip" \
    --output "$lint_dir/portable_swiftlint.zip"
  echo "$SWIFTLINT_SHA256  $lint_dir/portable_swiftlint.zip" | shasum -a 256 --check
  unzip -qo "$lint_dir/portable_swiftlint.zip" -d "$lint_dir"
fi
[[ "$("$lint_dir/swiftlint" version)" == "$SWIFTLINT_VERSION" ]]
