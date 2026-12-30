#!/bin/bash
# Xcode Run Script: build libbead_uniffi.a for the active SDK/arch.
set -euo pipefail

REPO_ROOT="${SRCROOT}/../.."
cd "${REPO_ROOT}"

TC="$(rustup show active-toolchain | cut -d' ' -f1)"
SYSROOT="$(rustup run "$TC" rustc --print sysroot)"
export PATH="$SYSROOT/bin:$PATH"

if [ "${PLATFORM_NAME:-}" = "iphonesimulator" ]; then
  if [ "${ARCHS:-}" = "arm64" ] || [ "${ARCHS:-}" = "arm64e" ]; then
    TARGET="aarch64-apple-ios-sim"
  else
    TARGET="x86_64-apple-ios"
  fi
else
  TARGET="aarch64-apple-ios"
fi

rustup target add "$TARGET" >/dev/null 2>&1 || true
rustup run "$TC" cargo build -p bead-uniffi --release --target "$TARGET"

DEST="${SRCROOT}/RustLibs"
mkdir -p "$DEST"
cp "${REPO_ROOT}/target/${TARGET}/release/libbead_uniffi.a" "${DEST}/libbead_uniffi.a"
echo "${TARGET}" > "${DEST}/active_target.txt"
echo "Rust FFI (${TARGET}) -> ${DEST}/libbead_uniffi.a"