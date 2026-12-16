# Shared by scripts/run-local.sh and scripts/test.sh. Source it from the repo root.
# shellcheck shell=bash

# Swift source folders of a target in project.yml (default: Slab), so new
# folders are picked up automatically. Resources is handled separately.
target_source_dirs() {
  awk -v target="${1:-Slab}" '
    /^targets:/ { in_targets = 1; next }
    in_targets && $0 == "  " target ":" { in_target = 1; next }
    in_target && /^  [^ ]/ { exit }
    in_target && /^    sources:/ { in_sources = 1; next }
    in_sources && /^    [^ ]/ { in_sources = 0 }
    in_sources && /- path:/ {
      sub(/.*- path:[[:space:]]*/, ""); gsub(/["[:space:]]/, "")
      if ($0 != "Resources") print
    }
  ' project.yml
}

# Symlink each source folder of a target into a SwiftPM target folder.
# Usage: link_target_sources <target> <dest>
link_target_sources() {
  local target="$1" dest="$2" dir
  while read -r dir; do
    mkdir -p "$(dirname "$dest/$dir")"
    ln -s "$PWD/$dir" "$dest/$dir"
  done < <(target_source_dirs "$target")
}

# KeyboardShortcuts 2.0.1 is the newest release whose manifest builds with
# Swift 5.9 (Xcode builds resolve the version in project.yml instead).
# Patched for a plain SwiftPM build:
#   - #Preview blocks need Xcode's macro plugin, so they're removed.
#   - Its strings are copied into the app's Resources and read from the main
#     bundle. (SwiftPM would look for a resource bundle at the root of the
#     .app, which code signing rejects.)
# Sets KS to the package path.
prepare_keyboard_shortcuts() {
  local version="2.0.1"
  KS="$PWD/.build/deps-$version/KeyboardShortcuts"   # folder name = package identity
  local revision
  revision="$(awk '/^  KeyboardShortcuts:/{p=1} p && /^    revision:/{print $2; exit}' project.yml)"
  if [[ -f "$KS/.slab-patched" && "$(git -C "$KS" rev-parse HEAD)" == "$revision" ]]; then
    return 0
  fi

  echo "Fetching KeyboardShortcuts ${version}…" >&2
  rm -rf "$KS"
  mkdir -p "$(dirname "$KS")"
  if ! git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$version" \
      https://github.com/sindresorhus/KeyboardShortcuts "$KS"; then
    echo "Couldn't download KeyboardShortcuts. Check your connection and try again." >&2
    return 1
  fi
  if [[ "$(git -C "$KS" rev-parse HEAD)" != "$revision" ]]; then
    echo "KeyboardShortcuts $version does not match the revision in project.yml." >&2
    return 1
  fi
  python3 - "$KS/Sources" <<'PY'
import pathlib, sys
for f in pathlib.Path(sys.argv[1]).rglob("*.swift"):
    s = f.read_text()
    if "#Preview" not in s:
        continue
    out, i = [], 0
    while (j := s.find("#Preview", i)) >= 0:
        out.append(s[i:j])
        k, depth = s.index("{", j), 0
        while True:
            depth += {"{": 1, "}": -1}.get(s[k], 0)
            k += 1
            if depth == 0:
                break
        i = k
    out.append(s[i:])
    f.write_text("".join(out))
PY
  cat > "$KS/Package.swift" <<'SWIFT'
// swift-tools-version:5.9
import PackageDescription

let package = Package(
	name: "KeyboardShortcuts",
	platforms: [.macOS(.v10_15)],
	products: [.library(name: "KeyboardShortcuts", targets: ["KeyboardShortcuts"])],
	targets: [.target(name: "KeyboardShortcuts", exclude: ["Localization"])]
)
SWIFT
  cat > "$KS/Sources/KeyboardShortcuts/_SlabLocalBundle.swift" <<'SWIFT'
import Foundation

// Slab's SwiftPM builds copy this package's .lproj folders into the app's
// Resources, so its localized strings come from the main bundle.
extension Bundle {
	static let module = Bundle.main
}
SWIFT
  touch "$KS/.slab-patched"
}

require_command_line_tools() {
  if ! xcode-select -p >/dev/null 2>&1; then
    echo "Install the Command Line Tools first: xcode-select --install" >&2
    exit 1
  fi
}
