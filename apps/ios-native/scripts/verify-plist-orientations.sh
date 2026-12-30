#!/usr/bin/env bash
# Ensures App Store–required iPad orientations survive XcodeGen and manual edits.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PLIST="$ROOT/Beadsmith/Info.plist"

if ! /usr/bin/plutil -lint "$PLIST" >/dev/null; then
  echo "Invalid Info.plist: $PLIST" >&2
  exit 1
fi

if ! /usr/bin/grep -q '<key>UISupportedInterfaceOrientations</key>' "$PLIST"; then
  echo "Missing Info.plist key: UISupportedInterfaceOrientations" >&2
  exit 1
fi

# plutil -extract fails on device-variant keys containing '~'; use PlistBuddy or grep.
if ! /usr/libexec/PlistBuddy -c "Print :UISupportedInterfaceOrientations~ipad" "$PLIST" >/dev/null 2>&1; then
  echo "Missing Info.plist key: UISupportedInterfaceOrientations~ipad" >&2
  exit 1
fi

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

ipad_lines="$(/usr/libexec/PlistBuddy -c "Print :UISupportedInterfaceOrientations~ipad" "$PLIST" 2>/dev/null | /usr/bin/wc -l | tr -d ' ')"
if [ "${ipad_lines:-0}" -lt 4 ]; then
  echo "UISupportedInterfaceOrientations~ipad must list four orientations" >&2
  exit 1
fi

echo "Info.plist orientation keys OK"