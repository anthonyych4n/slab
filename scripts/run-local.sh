#!/usr/bin/env bash
# Build Slab.app with just the Swift command-line tools (no Xcode) and run it.
#
#   scripts/run-local.sh             build (release) and launch
#   scripts/run-local.sh --install   build, copy to /Applications, launch from there
#   scripts/run-local.sh --no-open   build only
#
# The app lands in build/Slab.app, ad-hoc signed. It's for trying Slab on this
# Mac. App Store and notarized builds come from Xcode (see docs/APP_STORE.md).
#
# Environment overrides: BUNDLE_ID, CONFIG (release|debug), OUT (output folder).
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"

OPEN=1
INSTALL=0
for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=1 ;;
    --no-open) OPEN=0 ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

# shellcheck source=scripts/lib/common.sh
source scripts/lib/common.sh
require_command_line_tools

CONFIG="${CONFIG:-release}"
BUNDLE_ID="${BUNDLE_ID:-com.anthonychan.slab}"
OUT="${OUT:-$ROOT/build}"
APP="$OUT/Slab.app"
WORK="$ROOT/.build/local"

version_of() { sed -nE "s/^[[:space:]]*$1:[[:space:]]*\"?([^\"]+)\"?[[:space:]]*$/\1/p" project.yml | head -1; }
MARKETING_VERSION="$(version_of MARKETING_VERSION)"
BUILD_NUMBER="$(version_of CURRENT_PROJECT_VERSION)"

# 1. KeyboardShortcuts, patched for a plain SwiftPM build (see lib/common.sh).
prepare_keyboard_shortcuts

# 2. A throwaway package that compiles the app's sources as one executable.
#    The app, plus the slab-mcp helper that AI assistants launch.
PKG="$WORK/package"
rm -rf "$PKG/Sources"
mkdir -p "$PKG/Sources/Slab" "$PKG/Sources/slab-mcp"
link_target_sources Slab "$PKG/Sources/Slab"
link_target_sources slab-mcp "$PKG/Sources/slab-mcp"
cat > "$PKG/Package.swift" <<SWIFT
// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SlabLocal",
    platforms: [.macOS(.v13)],
    dependencies: [.package(path: "$KS")],
    targets: [
        .executableTarget(name: "Slab", dependencies: ["KeyboardShortcuts"], path: "Sources/Slab"),
        .executableTarget(name: "slab-mcp", path: "Sources/slab-mcp"),
    ]
)
SWIFT

echo "Building Slab $MARKETING_VERSION ($BUILD_NUMBER), $CONFIG…"
LOG="$WORK/build.log"
if ! swift build --package-path "$PKG" -c "$CONFIG" >"$LOG" 2>&1; then
  grep -v -E "PlatformPath|XCTest" "$LOG" >&2 || true
  echo "Build failed. Full log: $LOG" >&2
  exit 1
fi
BIN_DIR="$(swift build --package-path "$PKG" -c "$CONFIG" --show-bin-path 2>/dev/null)"
BIN="$BIN_DIR/Slab"

# 3. Assemble Slab.app.
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Slab"
printf 'APPL????' > "$APP/Contents/PkgInfo"

PLIST="$APP/Contents/Info.plist"
cp Info.plist "$PLIST"
plutil -replace CFBundleExecutable -string Slab "$PLIST"
plutil -replace CFBundleIdentifier -string "$BUNDLE_ID" "$PLIST"
plutil -replace CFBundleDevelopmentRegion -string en "$PLIST"
plutil -replace CFBundleShortVersionString -string "$MARKETING_VERSION" "$PLIST"
plutil -replace CFBundleVersion -string "$BUILD_NUMBER" "$PLIST"
plutil -replace CFBundleIconFile -string AppIcon "$PLIST"

ICONSET="$WORK/AppIcon.iconset"
rm -rf "$ICONSET" && mkdir -p "$ICONSET"
cp Resources/Assets.xcassets/AppIcon.appiconset/icon_*.png "$ICONSET/"
iconutil -c icns -o "$APP/Contents/Resources/AppIcon.icns" "$ICONSET"
cp Resources/PrivacyInfo.xcprivacy "$APP/Contents/Resources/"
cp -R "$KS/Sources/KeyboardShortcuts/Localization/"*.lproj "$APP/Contents/Resources/"

# The AI-assistant helper (see docs/MCP.md), signed before the app seals it.
mkdir -p "$APP/Contents/Helpers"
install -m 755 "$BIN_DIR/slab-mcp" "$APP/Contents/Helpers/slab-mcp"
codesign --force --sign - "$APP/Contents/Helpers/slab-mcp" >/dev/null 2>&1

codesign --force --sign - "$APP" >/dev/null 2>&1
codesign --verify --strict "$APP"
echo "Built $APP"

# 4. Install and launch.
if [[ $INSTALL == 1 ]]; then
  pkill -x Slab 2>/dev/null && sleep 0.5 || true
  rm -rf /Applications/Slab.app
  ditto "$APP" /Applications/Slab.app
  APP=/Applications/Slab.app
  echo "Installed $APP"
fi

if [[ $OPEN == 1 ]]; then
  pkill -x Slab 2>/dev/null && sleep 0.5 || true
  open "$APP"
  cat <<MSG

Slab is running: look for its icon in the menu bar.
- Grant Accessibility access when asked (System Settings ▸ Privacy & Security ▸ Accessibility).
- Every rebuild is a new ad-hoc signature, so macOS may stop trusting the old
  grant. If snapping stops working after a rebuild, reset and grant again:
    tccutil reset Accessibility $BUNDLE_ID
MSG
fi
