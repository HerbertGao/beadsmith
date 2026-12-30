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
golden), macOS, and Windows — see
[.github/workflows/ci.yml](../.github/workflows/ci.yml).

## Mobile app

Prerequisites and native Rust rebuild steps:
[apps/mobile/README.md](../apps/mobile/README.md).

```bash
cd apps/mobile
flutter pub get
flutter analyze
flutter test
```

After changing `bead-core` or `bead-ffi`, rebuild native libraries before
`flutter run` or device integration tests.

## Store release

App Store / Google Play signing and upload pipelines are **not** configured in
this repository (Android release builds may still use placeholder signing; see
mobile README and Gradle config).