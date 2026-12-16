#!/usr/bin/env bash
# Submit a zip or DMG. Staple only after the Apple service accepts it.
set -euo pipefail
upload="$1"
target="$2"
credentials=(--key "$RUNNER_TEMP/AuthKey.p8" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER_ID")
result="$RUNNER_TEMP/notary-result.json"
xcrun notarytool submit "$upload" "${credentials[@]}" --wait --output-format json > "$result"
status="$(plutil -extract status raw "$result")"
id="$(plutil -extract id raw "$result")"
echo "Notary submission $id returned $status"
if [[ "$status" != Accepted ]]; then
  xcrun notarytool log "$id" "${credentials[@]}" || true
  exit 1
fi
xcrun stapler staple "$target"
xcrun stapler validate "$target"
