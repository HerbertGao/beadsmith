#!/usr/bin/env bash
# Verify a built iOS Runner executable still exports FRB symbols (Release archive
# gate). Run on macOS after:
#   crates/bead-ffi/scripts/build-ios.sh aarch64-apple-ios
#   cd apps/mobile && flutter build ios --release --no-codesign
#   crates/bead-ffi/scripts/verify-ios-runner-symbols.sh \
#     apps/mobile/build/ios/iphoneos/Runner.app/Runner
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "usage: $0 <path/to/Runner executable>" >&2
  exit 1
fi

RUNNER="$1"
if [ ! -f "$RUNNER" ]; then
  echo "error: Runner binary not found: $RUNNER" >&2
  exit 1
fi

if ! command -v nm >/dev/null; then
  echo "error: nm(1) required (macOS Xcode toolchain)" >&2
  exit 1
fi

# FRB looks up "frb_get_rust_content_hash" via dlsym; Mach-O lists _prefixed names.
if ! nm -gU "$RUNNER" 2>/dev/null | grep -q '_frb_get_rust_content_hash'; then
  echo "error: _frb_get_rust_content_hash missing from $RUNNER" >&2
  echo "hint: check DEAD_CODE_STRIPPING, STRIP_STYLE, and bead_ffi.xcconfig force_load" >&2
  nm -gU "$RUNNER" 2>/dev/null | grep -i frb | head -20 || true
  exit 1
fi

if ! nm -gU "$RUNNER" 2>/dev/null | grep -qi bead; then
  echo "warning: no bead-related globals in Runner (engine may still be present)" >&2
fi

echo "ok: _frb_get_rust_content_hash present in $RUNNER"