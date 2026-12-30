# Architecture

Internal layout and design rules for Beadsmith. For contributor guardrails in
short form, see [AGENTS.md](../AGENTS.md). For build and test commands, see
[development.md](development.md).

## High level

```text
┌──────────────────┐     ┌──────────────────┐
│ Flutter App      │     │ SwiftUI iOS App  │
│ (apps/mobile)    │     │ (apps/ios-native)│
└────────┬─────────┘     └────────┬─────────┘
         │                        │
         ▼                        ▼
┌─────────────┐           ┌─────────────┐
│  bead-ffi   │           │ bead-uniffi │
│    (FRB)    │           │  (UniFFI)   │
└──────┬──────┘           └──────┬──────┘
       │                        │
       └────────────┬───────────┘
                    ▼
             ┌─────────────┐
             │  bead-core  │
             └─────────────┘
```

The CLI calls `bead-core` directly. Mobile shells call it through `bead-ffi`
(Flutter) or `bead-uniffi` (native iOS; Android Compose later).

## Repository layout

```text
crates/bead-core/   Engine (no UI, no filesystem I/O)
crates/bead-cli/    CLI wrapper
crates/bead-ffi/    Flutter bridge (flutter_rust_bridge)
crates/bead-uniffi/ Native mobile bridge (UniFFI; shared contract)
apps/mobile/        Flutter shell (拼豆匠)
apps/ios-native/    SwiftUI iOS shell (拼豆匠)
palettes/           Bundled palette JSON
samples/            Sample inputs
tests/golden/       Golden fixtures
```

## Core design rules

### Isolation

`bead-core` must not depend on Flutter, mobile/desktop OS APIs, filesystem
access, UI, or clipboard. Callers pass bytes and options in; they receive
patterns, statistics, and rendered image bytes out.

### Determinism

Same inputs must yield identical outputs. No randomness unless explicitly
requested.

Per platform / architecture / `image` crate version:

- **Bit-exact across architectures:** pure-integer paths (`RgbMatcher`,
  statistics, renderer geometry, despeckle).
- **Not bit-exact across architectures:** default resize (`Triangle`, f32
  weights) and default `OklabMatcher` (and `LabMatcher`, via `cbrt`/`powf`).

Golden byte-freezing is therefore **canonical on arm64 Linux** (CI
`ubuntu-24.04-arm`). Other platforms assert float-independent structural
invariants. Same-device **CLI == FFI** checks complement this on mobile hosts.

### Source of truth

`BeadPattern` is the source of truth after palette matching. Preview, statistics,
and exports all derive from `BeadPattern`. Never derive statistics from rendered
images.

### Single orchestration entry

`pipeline::generate_pattern` is the only generation entry for external callers
(CLI, FFI). Do not re-assemble image → match → stats → render outside it.
`load_palette` and `pattern_json` remain public helpers; do not reach into
internal pipeline stages from outside.

### CLI as contract

If a frontend disagrees with `bead-cli` output for the same inputs, the bug is in
the frontend.

## bead-core modules

```text
bead-core/src/
  image/        decode, crop, resize, grid
  palette/      load, validate
  matcher/      ColorMatcher (Rgb, Lab, Oklab default)
  quantizer/    BeadReducer seam (GreedyReducer)
  cleanup/      despeckle (optional spatial post-process)
  gerstner/     opt-in Gerstner superpixel front end
  renderer/     preview + grid PNGs
  statistics/   counts and summary text
  models/       PaletteColor, PixelGrid, BeadPattern, ColorStat
  pipeline/     generate_pattern orchestration
  errors/
```

### Pipeline flow

```text
⓪ Dimension guard (width>0 && height>0)
   ↓
① Front end (GeneratorKind):
     Staged  : decode → crop → resize → PixelGrid
     Gerstner: decode → crop → superpixel assign
   ↓
② Reducer fail-fast (when max_colors set)
   ↓
③ Coloring (Staged: matcher; Gerstner: Oklab palette snap)
   ↓
④ Shared tail:
   optional GreedyReducer (max_colors)
   → optional despeckle
   → statistics → preview → grid
```

`GeneratorKind::Staged` is the default. `Gerstner` is photo-oriented and
opt-in; it requires cropped source dimensions ≥ target grid size.

Reduction runs on matched `BeadPattern` cells and only merges **real palette
beads**. Despeckle is opt-in, default off, and can harm thin lines on flat art.

### Data models

- `PixelGrid` — row-major RGB before matching (internal intermediate).
- `BeadPattern` — `{ width, height, cells: Vec<u16> }` row-major palette indices;
  no stored statistics.
- Statistics come from `count_colors(&BeadPattern, &Palette)` on demand.

### Swappable algorithms

Future or alternate algorithms should implement traits without changing the
pipeline shape:

```rust
pub trait BeadReducer
pub trait ColorMatcher
pub trait Renderer
```

## bead-cli

Argument parsing, file I/O, and calling `bead-core`. No algorithms.

## bead-ffi

Thin bridge: Dart types ↔ Rust, single `generate_pattern` call path, no
business logic. DTOs for pattern and stats live in the FFI crate so `bead-core`
stays unchanged.

## bead-uniffi

Thin bridge for native mobile: Swift / Kotlin bindings via UniFFI. Holds the
**shared mobile contract** (grid bounds, preset math, palette registry metadata,
`GenerateSettings` defaults, validation) so iOS and future Android stay aligned.
Generation still calls only `load_palette`, `generate_pattern`, and
`pattern_json`.

Native libraries are built via `apps/mobile` scripts (`build-ios.sh`,
`build-android.sh`; see [apps/mobile/README.md](../apps/mobile/README.md)).

## Flutter app

Three layers (MVP):

- **presentation** — screens, routing, widgets
- **application** — use cases (`GeneratePattern`, `CopySummary`, …)
- **infrastructure** — `PatternEngine`, palette registry, album/clipboard

No in-app project persistence yet; saving is via album export and copied summary
text.

## Errors and performance

- Core: `thiserror` → `Result<T, BeadError>`. CLI: `anyhow` only at the top
  level.
- Phase 1 engine work is single-threaded; `rayon` parallelization is a future
  option and must preserve deterministic ordering if added.

## Testing

See [development.md](development.md) and [tests/golden/README.md](../tests/golden/README.md).