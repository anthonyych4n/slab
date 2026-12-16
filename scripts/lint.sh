#!/usr/bin/env bash
# Lint the Mac app with a pinned SwiftLint, strict (any warning fails).
#
#   scripts/lint.sh          lint
#   scripts/lint.sh --fix    autocorrect what SwiftLint can, then lint
#
# Uses `swiftlint` from PATH when it's the pinned version. Otherwise it
# downloads the official portable binary once into .build/tools and checks
# its SHA-256, so local runs and CI always use the same rules engine.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="0.65.1"
SHA256="c1e429b0599cf1b516f369a2d9ec04eaf0e436f3c12b637df8851fa52ff694d0"
TOOLS=".build/tools/swiftlint-$VERSION"
BIN="$TOOLS/swiftlint"

if command -v swiftlint >/dev/null 2>&1 && [[ "$(swiftlint version 2>/dev/null)" == "$VERSION" ]]; then
  BIN="$(command -v swiftlint)"
elif [[ ! -x "$BIN" ]]; then
  echo "Downloading SwiftLint ${VERSION}…" >&2
  mkdir -p "$TOOLS"
  zip="$TOOLS/portable_swiftlint.zip"
  curl -fsSL -o "$zip" "https://github.com/realm/SwiftLint/releases/download/$VERSION/portable_swiftlint.zip"
  echo "$SHA256  $zip" | shasum -a 256 -c - >/dev/null
  unzip -q -o "$zip" -d "$TOOLS"
  rm -f "$zip"
fi

# Without Xcode, SwiftLint has to be told where SourceKit lives.
if [[ -z "${TOOLCHAIN_DIR:-}" && "$(xcode-select -p 2>/dev/null)" == *CommandLineTools* ]]; then
  export TOOLCHAIN_DIR=/Library/Developer/CommandLineTools
fi

if [[ "${1:-}" == "--fix" ]]; then
  shift
  "$BIN" --fix --quiet "$@"
fi
"$BIN" lint --strict --quiet "$@"
echo "SwiftLint: no violations."
