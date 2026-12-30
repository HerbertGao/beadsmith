# Beadsmith

Local-first **pixel bead pattern** generator: turn photos into grid patterns matched to real
bead palettes, with previews and per-color bead counts. All processing runs on-device; there
is no backend or image upload.

The Rust engine (`bead-core`) is the single source of truth. A thin CLI (`bead-cli`) and a
Flutter mobile app (`apps/mobile`, branded **拼豆匠**) call the same logic through `bead-ffi`.

## What you get

- Decode common image formats, center-crop + resize to a bead grid
- Match pixels to palette colors (default: Oklab perceptual matching)
- Optional color reduction, despeckle, and a Gerstner-style photo path
- `pattern.json`, preview/grid PNGs, and a copy-ready `summary.txt`

## Repository layout

```text
crates/bead-core/   Engine library (no UI / no filesystem I/O)
crates/bead-cli/    Command-line wrapper
crates/bead-ffi/    Flutter bridge (flutter_rust_bridge)
apps/mobile/        Flutter iOS + Android app
palettes/           Bundled palette JSON (see palettes/README.md)
samples/            Sample input images
tests/golden/       Golden fixtures and notes
```

## Prerequisites

- **Rust** (stable toolchain; CI uses current stable with `Cargo.lock`)
- **macOS / Linux / Windows** for the CLI and engine tests

For the mobile app, also see [apps/mobile/README.md](apps/mobile/README.md) (Flutter, Xcode,
Android NDK, and native build scripts).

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

Contributors should read [AGENTS.md](AGENTS.md) for architecture rules, then
[INIT.md](INIT.md) (product), [ARCHITECTURE.md](ARCHITECTURE.md) (internals), and
[ROADMAP.md](ROADMAP.md) (milestones; project is at **M9**).

Common commands:

```bash
cargo fmt --all
cargo clippy --locked --all-targets --all-features -- -D warnings
cargo test --locked --workspace --all-features
```

Golden tests: see [tests/golden/README.md](tests/golden/README.md). CI runs the workspace
tests on Ubuntu (including `ubuntu-24.04-arm` for byte-exact golden), macOS, and Windows
(see [.github/workflows/ci.yml](.github/workflows/ci.yml)).

Mobile:

```bash
cd apps/mobile
flutter pub get
flutter test
flutter analyze
```

After changing Rust code used by the app, rebuild native libraries as described in
`apps/mobile/README.md` before `flutter run` / device tests.

## Mobile app

End-user flow: pick image → crop → size/options → generate → preview and counts → save or
copy summary. Details, prerequisites, and platform build steps:
[apps/mobile/README.md](apps/mobile/README.md).

App Store / Google Play release signing and store upload are **not** set up in this repo yet
(release builds still use placeholder Android signing; see `ROADMAP.md` Post-M9).

## License

Source code is under [Apache-2.0](LICENSE). Third-party data attributions (e.g. palette
sources) are in [NOTICE](NOTICE).