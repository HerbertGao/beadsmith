#!/usr/bin/env bash
# Cross-compile bead-uniffi static libs for linking into apps/ios-native.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
OUT_DIR="${REPO_ROOT}/apps/ios-native/RustLibs"

if [ "$#" -gt 0 ]; then
  TARGETS=("$@")
else
  TARGETS=(aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios)
fi

rustup target add "${TARGETS[@]}" >/dev/null 2>&1 || true
TC="$(rustup show active-toolchain | cut -d' ' -f1)"
SYSROOT="$(rustup run "$TC" rustc --print sysroot)"

cd "$REPO_ROOT"
mkdir -p "$OUT_DIR"
for t in "${TARGETS[@]}"; do
  PATH="$SYSROOT/bin:$PATH" rustup run "$TC" \
    cargo build -p bead-uniffi --release --target "$t"
  dest="$OUT_DIR/$t"
  mkdir -p "$dest"
  cp "$REPO_ROOT/target/$t/release/libbead_uniffi.a" "$dest/"
  echo "built: $dest/libbead_uniffi.a"
done