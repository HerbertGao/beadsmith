# Beadsmith

Local-first **pixel bead pattern** generator: turn photos into grid patterns matched to real
bead palettes, with previews and per-color bead counts. All processing runs on-device; there
is no backend or image upload.

The Rust engine (`bead-core`) is the single source of truth. A thin CLI (`bead-cli`) and the
native iOS app (`apps/ios-native`, branded **拼豆匠**) call the same logic through
`bead-uniffi` (UniFFI).

## What you get

- Decode common image formats, center-crop + resize to a bead grid
- Match pixels to palette colors (default: Oklab perceptual matching)
- Optional color reduction, despeckle, and a Gerstner-style photo path
- `pattern.json`, preview/grid PNGs, and a copy-ready `summary.txt`

## Repository layout

```text
crates/bead-core/   Engine library (no UI / no filesystem I/O)
crates/bead-cli/    Command-line wrapper
crates/bead-uniffi/ Native mobile bridge (UniFFI)
apps/ios-native/    SwiftUI iOS app (拼豆匠)
palettes/           Bundled palette JSON (see palettes/README.md)
samples/            Sample input images
tests/golden/       Golden fixtures and notes
```

## Prerequisites

- **Rust** (stable toolchain; CI uses current stable with `Cargo.lock`)
- **macOS / Linux / Windows** for the CLI and engine tests

For the iOS app, see [apps/ios-native/README.md](apps/ios-native/README.md) (Xcode, XcodeGen,
and Rust iOS targets).

## Build

From the repository root:

```bash
cargo build
```

Release binaries:

```bash
cargo build --release -p bead-cli
# target/release/bead-cli
```

## CLI usage

List built-in palettes (14 IDs compiled into the CLI, kept in sync with `palettes/*.json`):

```bash
cargo run -p bead-cli -- palette list
```

Validate a palette file:

```bash
cargo run -p bead-cli -- palette validate palettes/mard.json
```

Generate a pattern (writes four files into the output directory):

```bash
cargo run -p bead-cli -- generate \
  --input samples/gradient.png \
  --palette palettes/mard.json \
  --width 32 \
  --height 32 \
  --output /tmp/beadsmith-out
```

Outputs:

| File | Purpose |
|------|---------|
| `pattern.json` | Serialized pattern + metadata |
| `preview.png` | Colored bead preview |
| `grid.png` | Grid rendering (development aid) |
| `summary.txt` | Per-color counts (text) |

Useful flags (see `bead-cli generate --help`):

- `--matcher rgb|lab|oklab` (default `oklab`)
- `--generator staged|gerstner` (default `staged`)
- `--max-colors N` — limit distinct bead colors after matching
- `--despeckle N` — remove isolated regions up to N beads (`0` = off)

`bead-cli inspect` is a documented stub (non-zero exit, “coming soon”).

## Development & testing

Contributors should read [AGENTS.md](AGENTS.md), then
[docs/architecture.md](docs/architecture.md) and
[docs/development.md](docs/development.md).

Common commands:

```bash
cargo fmt --all
cargo clippy --locked --all-targets --all-features -- -D warnings
cargo test --locked --workspace --all-features
```

Golden tests: see [tests/golden/README.md](tests/golden/README.md). CI runs the workspace
tests on Ubuntu (including `ubuntu-24.04-arm` for byte-exact golden), macOS, and Windows,
and an **ios-native** simulator build on macOS
(see [.github/workflows/ci.yml](.github/workflows/ci.yml)).

## Mobile app

End-user flow on iOS: pick image → crop → size/options → generate → preview and counts →
save or copy summary. Build and run steps:
[apps/ios-native/README.md](apps/ios-native/README.md).

App Store release signing and upload are **not** fully automated in this repo yet; see
`docs/development.md` and the ios-native README.

## License

Source code is under [Apache-2.0](LICENSE). Third-party data attributions (e.g. palette
sources) are in [NOTICE](NOTICE).