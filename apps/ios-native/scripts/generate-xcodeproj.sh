#!/usr/bin/env bash
# Canonical project generation: XcodeGen + iPad orientation keys + verification.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

xcodegen generate
bash scripts/ensure-ipad-orientations.sh
bash scripts/verify-plist-orientations.sh

echo "Beadsmith.xcodeproj ready"