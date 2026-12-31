# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added

- Mobile result grid: per-cell palette **code** labels on the in-app pegboard
  preview (omit when cells are too small; pinch-zoom to read dense patterns).
- `CHANGELOG.md` for release notes.

### Removed

- Legacy Flutter app (`apps/mobile/`) and `bead-ffi` (flutter_rust_bridge).
- CI workflow `.github/workflows/flutter.yml` (Flutter analyze/test and iOS
  Runner FFI symbol checks). Native iOS coverage remains in
  `.github/workflows/ci.yml` (`ios-native` simulator build).

### Fixed

- `bead-core`: apply JPEG **EXIF orientation** when decoding input images so
  crop and pattern generation match the photo as displayed on device.