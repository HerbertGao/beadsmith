#!/usr/bin/env bash
# List global defined symbols from a Rust staticlib (.a). Apple's nm on recent
# Xcode cannot read Rust's LLVM object attributes; use the rustup llvm-nm that
# matches the compiler that built the archive.
set -euo pipefail

usage() {
  echo "usage: $0 <libbead_ffi.a>" >&2
  exit 1
}

[ "$#" -eq 1 ] || usage
LIB="$1"
[ -f "$LIB" ] || {
  echo "error: not found: $LIB" >&2
  exit 1
}

if [ -n "${BEAD_FFI_NM:-}" ]; then
  exec "$BEAD_FFI_NM" -gU "$LIB"
fi

if command -v rustup >/dev/null 2>&1; then
  TC="${BEAD_FFI_TOOLCHAIN:-$(rustup show active-toolchain | cut -d' ' -f1)}"
  rustup component add llvm-tools --toolchain "$TC" >/dev/null 2>&1 || true
  SYSROOT="$(rustup run "$TC" rustc --print sysroot)"
  HOST="$(rustup run "$TC" rustc -vV | awk '/^host: / {print $2}')"
  LLVM_NM="$SYSROOT/lib/rustlib/$HOST/bin/llvm-nm"
  if [ -x "$LLVM_NM" ]; then
    # Match Apple nm -gU (globals, omit undefined).
    exec "$LLVM_NM" -g --defined-only "$LIB"
  fi
fi

exec nm -gU "$LIB"