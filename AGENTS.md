# AGENTS.md

Guidance for working in this repository.

## What this is

Beadsmith — a local-first pixel bead pattern generator. A reusable Rust engine
(`bead-core`) turns images into bead-art patterns; thin frontends (CLI and
native mobile via UniFFI) wrap it. Everything runs on-device; no backend.

Read [docs/architecture.md](docs/architecture.md) before non-trivial engine or
bridge work, and [docs/development.md](docs/development.md) for tests and CI.

## Layout

```text
crates/bead-core/   engine: all image/palette/pattern logic (library)
crates/bead-cli/    CLI wrapper over bead-core (no algorithms)
crates/bead-uniffi/ UniFFI bridge for native mobile shells
apps/ios-native/    SwiftUI iOS shell
palettes/           bundled palette JSON
samples/            sample inputs
tests/golden/       cross-platform golden fixtures
```

## Hard rules

1. **`bead-core` knows nothing about UI, filesystem, Flutter, or platforms.**
   Data in (bytes, options, palette), data out (pattern, stats, images).
2. **Deterministic.** Same input ⇒ identical output. No randomness unless
   explicitly requested. This is a gate, not a nicety — golden tests and
   same-device **CLI == UniFFI** checks depend on it.
3. **`BeadPattern` is the source of truth.** Preview, statistics, and exports
   all derive from it. Never derive statistics from rendered images.
4. **`pipeline::generate_pattern` is the only generation/orchestration entry**
   for external callers (CLI, FFI): don't re-assemble the
   image→match→stats→render pipeline outside it. Input parsing (`load_palette`)
   and output serialization (`pattern_json`) stay public helpers — the rule
   forbids redoing orchestration externally, not exposing more than one `pub fn`.
   Don't reach into internal pipeline stages from outside.
5. **The CLI is the contract.** If a frontend disagrees with `bead-cli`, the
   bug is in the frontend.

## Build & test

```bash
cargo build
cargo test          # unit + golden tests live in-crate / under tests/golden
cargo run -p bead-cli -- --help
```

iOS shell: see [apps/ios-native/README.md](apps/ios-native/README.md).

## Conventions

- Errors: `thiserror` in core, expose `Result<T, BeadError>`. `anyhow` in the
  CLI only.
- Future algorithms slot in behind traits (`BeadReducer`, `ColorMatcher`,
  `Renderer`) without touching the pipeline.
- Performance: single-threaded through Phase 1; `rayon` arrives in Phase 2.