#!/usr/bin/env bash
# Idempotent: guarantees iPad orientation keys after XcodeGen (YAML '~' keys are fragile).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PLIST="$ROOT/Beadsmith/Info.plist"
BUDDY=/usr/libexec/PlistBuddy

orientations=(
  UIInterfaceOrientationPortrait
  UIInterfaceOrientationPortraitUpsideDown
  UIInterfaceOrientationLandscapeLeft
  UIInterfaceOrientationLandscapeRight
)

if ! "$BUDDY" -c "Print :UISupportedInterfaceOrientations~ipad" "$PLIST" >/dev/null 2>&1; then
  "$BUDDY" -c "Add :UISupportedInterfaceOrientations~ipad array" "$PLIST"
fi

# Reset to exactly four entries (XcodeGen may write a partial list).
while "$BUDDY" -c "Delete :UISupportedInterfaceOrientations~ipad:0" "$PLIST" >/dev/null 2>&1; do
  :
done

idx=0
for orient in "${orientations[@]}"; do
  "$BUDDY" -c "Add :UISupportedInterfaceOrientations~ipad:$idx string $orient" "$PLIST"
  idx=$((idx + 1))
done

if ! "$BUDDY" -c "Print :UISupportedInterfaceOrientations" "$PLIST" >/dev/null 2>&1; then
  "$BUDDY" -c "Add :UISupportedInterfaceOrientations array" "$PLIST"
  "$BUDDY" -c "Add :UISupportedInterfaceOrientations:0 string UIInterfaceOrientationPortrait" "$PLIST"
fi

echo "Ensured iPad interface orientations in $PLIST"