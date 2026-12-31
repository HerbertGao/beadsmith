# Development

Commands and checks for working on Beadsmith. Architecture rules live in
[AGENTS.md](../AGENTS.md) and [architecture.md](architecture.md).

## Rust workspace

From the repository root:

```bash
cargo build
cargo fmt --all
cargo clippy --locked --all-targets --all-features -- -D warnings
cargo test --locked --workspace --all-features
```

CLI smoke tests:

```bash
cargo run -p bead-cli -- --help
cargo run -p bead-cli -- palette list
```

Release CLI binary:

```bash
cargo build --release -p bead-cli
```

Benchmarks (Criterion, optional):

```bash
cargo bench -p bead-core
```

## Golden tests

Regression fixtures live under [tests/golden/](../tests/golden/). The test
driver is `crates/bead-cli/tests/golden.rs`; it exercises `generate_pattern`
directly (same bytes the CLI writes to disk).

Read [tests/golden/README.md](../tests/golden/README.md) before changing defaults
(resize filter, matcher, fixture, or cell size) or bumping dependencies that
affect image/color output.

CI runs workspace tests on Ubuntu (including `ubuntu-24.04-arm` for byte-exact
golden), macOS, and Windows, plus an **ios-native** simulator build on macOS —
see [.github/workflows/ci.yml](../.github/workflows/ci.yml).

## iOS app

Prerequisites, XcodeGen, Rust iOS cross-compile, and binding regeneration:
[apps/ios-native/README.md](../apps/ios-native/README.md).

After changing `bead-core` or `bead-uniffi`, rebuild the static library (Xcode
「Build Rust」script or `crates/bead-uniffi/scripts/build-ios.sh`) before running
on device or simulator.

## Store release

App Store signing and upload pipelines are **not** fully configured in this
repository. See the ios-native README and Xcode project settings.