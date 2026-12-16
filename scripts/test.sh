#!/usr/bin/env bash
# Run the unit tests in Tests/ with just the Swift command-line tools.
#
#   scripts/test.sh              run every test
#   scripts/test.sh Picker       only tests whose "Class.testName" contains "Picker"
#
# Compiles the app's sources, Tests/*.swift and a small XCTest stand-in
# (scripts/lib/XCTestShim.swift) into one executable and runs each test in
# file order, with setUp/tearDown. Exits non-zero if anything fails.
# Xcode and CI run the same files under real XCTest (xcodebuild test).
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
FILTER="${1:-}"

# shellcheck source=scripts/lib/common.sh
source scripts/lib/common.sh
require_command_line_tools
prepare_keyboard_shortcuts

WORK="$ROOT/.build/test"
PKG="$WORK/package"
SRC="$PKG/Sources/SlabTestRunner"
rm -rf "$PKG/Sources"
mkdir -p "$SRC"

# App sources: whole folders, except App/main.swift (the runner has its own).
while read -r dir; do
  if [[ "$dir" == "App" ]]; then
    for f in "$ROOT"/App/*.swift; do
      [[ "$(basename "$f")" == "main.swift" ]] && continue
      ln -s "$f" "$SRC/App_$(basename "$f")"
    done
  else
    mkdir -p "$(dirname "$SRC/$dir")"
    ln -s "$ROOT/$dir" "$SRC/$dir"
  fi
done < <(target_source_dirs Slab)

# Test files, compiled into the same module as the app.
mkdir -p "$SRC/Tests"
for f in "$ROOT"/Tests/*.swift; do
  grep -v -E '^(@testable )?import (XCTest|Slab)$' "$f" > "$SRC/Tests/$(basename "$f")"
done
cp scripts/lib/XCTestShim.swift "$SRC/XCTestShim.swift"

# main.swift: call every test method of every XCTestCase subclass, in order.
python3 - "$ROOT/Tests" "$FILTER" > "$SRC/main.swift" <<'PY'
import pathlib, re, sys
tests_dir, flt = pathlib.Path(sys.argv[1]), sys.argv[2]
print("import AppKit")
print("_ = NSApplication.shared")
print("NSApp.setActivationPolicy(.prohibited)")
print("MainActor.assumeIsolated {")
class_re = re.compile(r'^\s*(?:@MainActor\s+)?(?:final\s+)?class\s+(\w+)\s*:\s*XCTestCase\b', re.M)
for path in sorted(tests_dir.glob("*.swift")):
    src = path.read_text()
    matches = list(class_re.finditer(src))
    for i, m in enumerate(matches):
        body = src[m.end(): matches[i + 1].start() if i + 1 < len(matches) else len(src)]
        for t in re.finditer(r'func\s+(test\w+)\s*\(\s*\)\s*(async\s+)?(throws)?', body):
            name, is_async, throws = t.group(1), t.group(2), t.group(3)
            ident = f"{m.group(1)}.{name}"
            if flt and flt not in ident:
                continue
            if is_async:
                print("    _skipped += 1")
                print(f'    print("  ○ {ident} (skipped: async tests need Xcode)")')
                continue
            call = f"try $0.{name}()" if throws else f"$0.{name}()"
            print(f'    _run({m.group(1)}.self, "{name}") {{ {call} }}')
print("}")
print("_finish()")
PY

cat > "$PKG/Package.swift" <<SWIFT
// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SlabTests",
    // The runner itself needs macOS 14 (MainActor.assumeIsolated). The app's
    // macOS 13 availability is checked by the real builds (run-local, Xcode).
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "$KS")],
    targets: [
        .executableTarget(name: "SlabTestRunner", dependencies: ["KeyboardShortcuts"],
                          path: "Sources/SlabTestRunner"),
    ]
)
SWIFT

echo "Building tests…"
LOG="$WORK/build.log"
if ! swift build --package-path "$PKG" >"$LOG" 2>&1; then
  grep -E "error:" "$LOG" | sort -u >&2 || cat "$LOG" >&2
  echo "Test build failed. Full log: $LOG" >&2
  exit 1
fi
BIN="$(swift build --package-path "$PKG" --show-bin-path 2>/dev/null)/SlabTestRunner"

# Tests that touch UserDefaults use the runner's own domain, never Slab's.
"$BIN"
