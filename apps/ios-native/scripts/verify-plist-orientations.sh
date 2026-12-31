#!/usr/bin/env bash
# Ensures App Store–required iPad orientations are present in Beadsmith/Info.plist.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PLIST="${1:-$ROOT/Beadsmith/Info.plist}"
BUDDY=/usr/libexec/PlistBuddy

ipad_orients=(
  UIInterfaceOrientationPortrait
  UIInterfaceOrientationPortraitUpsideDown
  UIInterfaceOrientationLandscapeLeft
  UIInterfaceOrientationLandscapeRight
)

if ! /usr/bin/plutil -lint "$PLIST" >/dev/null; then
  echo "Invalid Info.plist: $PLIST" >&2
  exit 1
fi

if ! "$BUDDY" -c "Print :UISupportedInterfaceOrientations~ipad" "$PLIST" >/dev/null 2>&1; then
  echo "Missing Info.plist key: UISupportedInterfaceOrientations~ipad" >&2
  exit 1
fi

iphone_orient="$("$BUDDY" -c "Print :UISupportedInterfaceOrientations:0" "$PLIST" 2>/dev/null || true)"
if [ "$iphone_orient" != "UIInterfaceOrientationPortrait" ]; then
  echo "iPhone UISupportedInterfaceOrientations:0 must be UIInterfaceOrientationPortrait (got: ${iphone_orient:-<missing>})" >&2
  exit 1
fi

idx=0
for expected in "${ipad_orients[@]}"; do
  actual="$("$BUDDY" -c "Print :UISupportedInterfaceOrientations~ipad:$idx" "$PLIST" 2>/dev/null || true)"
  if [ "$actual" != "$expected" ]; then
    echo "UISupportedInterfaceOrientations~ipad:$idx expected $expected, got ${actual:-<missing>}" >&2
    exit 1
  fi
  idx=$((idx + 1))
done

if "$BUDDY" -c "Print :UISupportedInterfaceOrientations~ipad:$idx" "$PLIST" >/dev/null 2>&1; then
  echo "UISupportedInterfaceOrientations~ipad has more than four entries" >&2
  exit 1
fi

echo "Info.plist orientation keys OK"