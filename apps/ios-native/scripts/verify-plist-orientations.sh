#!/usr/bin/env bash
# Ensures App Store–required iPad orientations survive XcodeGen and manual edits.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PLIST="$ROOT/Beadsmith/Info.plist"

if ! /usr/bin/plutil -lint "$PLIST" >/dev/null; then
  echo "Invalid Info.plist: $PLIST" >&2
  exit 1
fi

require_key() {
  local key="$1"
  if ! /usr/bin/plutil -extract "$key" xml1 "$PLIST" >/dev/null 2>&1; then
    echo "Missing Info.plist key: $key" >&2
    exit 1
  fi
}

require_key UISupportedInterfaceOrientations
require_key UISupportedInterfaceOrientations~ipad

for orient in \
  UIInterfaceOrientationPortrait \
  UIInterfaceOrientationPortraitUpsideDown \
  UIInterfaceOrientationLandscapeLeft \
  UIInterfaceOrientationLandscapeRight
do
  if ! /usr/bin/grep -q "$orient" "$PLIST"; then
    echo "Expected iPad orientation $orient in $PLIST" >&2
    exit 1
  fi
done

iphone_portrait_count="$(/usr/bin/grep -c UIInterfaceOrientationPortrait "$PLIST" || true)"
if [ "${iphone_portrait_count}" -lt 1 ]; then
  echo "iPhone portrait orientation missing in $PLIST" >&2
  exit 1
fi

echo "Info.plist orientation keys OK"