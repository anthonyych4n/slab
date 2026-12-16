#!/usr/bin/env bash
# Stage the verified direct-download app and Applications shortcut.
# The release workflow signs and notarizes this image before publishing.
set -euo pipefail
app="${1:-build/Slab.app}"
image="${2:-build/Slab-local.dmg}"
python3 "$(dirname "$0")/verify-app.py" "$app"

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$(dirname "$image")"
ditto "$app" "$stage/Slab.app"
ln -s /Applications "$stage/Applications"
hdiutil create -volname Slab -srcfolder "$stage" -ov -format UDZO "$image"
hdiutil verify "$image"
