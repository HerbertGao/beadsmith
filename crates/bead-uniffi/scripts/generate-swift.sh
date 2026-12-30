#!/usr/bin/env bash
# Regenerate Swift UniFFI bindings into apps/ios-native/Generated/
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
OUT="$REPO_ROOT/apps/ios-native/Generated"

cd "$REPO_ROOT"
rustup run stable cargo build -p bead-uniffi --release
rustup run stable cargo run -p bead-uniffi --bin uniffi-bindgen -- \
  generate \
  --library "$REPO_ROOT/target/release/libbead_uniffi.a" \
  --language swift \
  --out-dir "$OUT"
echo "Swift bindings -> $OUT"