//! Engine data models. M2 introduces `PixelGrid`, the raw-RGB intermediate
//! produced before color matching. M3 adds `BeadPattern` (row-major palette
//! indices, with optional empty cells when the source image carries alpha) and
//! maps a `PixelGrid` into it; from then on `BeadPattern` is the source of truth
//! (AGENTS.md rule 3).

mod cells_serde;

pub use cells_serde::EMPTY_ALPHA_THRESHOLD;

/// A fixed-size, row-major grid of raw RGB pixels — one cell per bead, before
/// color matching. This is the M2 source of truth (pre-matching); it is a
/// transitional intermediate, not the final result (see design D1).
///
/// Pixels are stored row-major: `pixels[y * width + x]` is the cell at
/// `(x, y)`. The invariant `pixels.len() == width * height` holds. Length and
/// index arithmetic must be done in `usize` (`width as usize * height as
/// usize`), never as `u32` multiply/add, to avoid overflow on large grids.
///
/// The invariant is maintained by `resize_image`. Because the fields are
/// `pub`, an external caller can construct a `PixelGrid` directly; such a
/// caller is responsible for satisfying `pixels.len() == width * height`,
/// otherwise downstream by-index cell access is wrong (see design D1).
#[derive(Debug, Clone, PartialEq)]
pub struct PixelGrid {
    /// Grid width in cells.
    pub width: u32,
    /// Grid height in cells.
    pub height: u32,
    /// Row-major raw RGB pixels; `pixels[y * width + x]` is cell `(x, y)`.
    pub pixels: Vec<[u8; 3]>,
    /// Per-pixel alpha 0–255, same length as `pixels`. An **empty** vector means
    /// all pixels are fully opaque (legacy / RGB-only grids).
    pub alphas: Vec<u8>,
}

impl PixelGrid {
    /// Alpha at `idx`, or 255 when `alphas` is empty.
    pub fn alpha_at(&self, idx: usize) -> u8 {
        self.alphas.get(idx).copied().unwrap_or(255)
    }
}

/// The color-matched pattern — the source of truth from M3 onward (AGENTS.md
/// rule 3 / design D1/D6). Preview (M5), statistics (M4), and exports all
/// derive from it; nothing is reconstructed from a rendered image.
///
/// Cells are stored row-major: `cells[y * width + x]` is `Some(palette index)`
/// for a bead, or `None` for a transparent / background cell. Each index is into
/// the matcher's palette (declared JSON order, see [`crate::matcher`]). The
/// invariant `cells.len() == width * height` holds.
///
/// The invariant is produced by [`crate::matcher::match_pattern`] from a valid
/// `PixelGrid`. Because the fields are `pub`, an external caller can construct a
/// `BeadPattern` directly; such a caller is responsible for satisfying
/// `cells.len() == width * height`, otherwise by-index cell access is wrong
/// (same caveat as `PixelGrid`).
///
/// There is **no `stats` field** — per-color statistics are a derived artifact
/// (see M4-D1).
///
/// Derives `PartialEq` (for `assert_eq!` and golden comparison) but
/// deliberately **not** `Eq` — same choice as `PixelGrid` (design D1).
///
/// Derives `serde::Serialize` (M6-D4/D5): the pattern is serialized into the
/// CLI's `pattern.json` (via `pipeline::pattern_json`). It is **write-only** —
/// no `Deserialize` (M6 only writes patterns, never reads them back, D5).
#[derive(Debug, Clone, PartialEq, serde::Serialize)]
pub struct BeadPattern {
    /// Pattern width in cells.
    pub width: u32,
    /// Pattern height in cells.
    pub height: u32,
    /// Row-major cells; `None` = empty (no bead).
    #[serde(serialize_with = "cells_serde::serialize_cells")]
    pub cells: Vec<Option<u16>>,
}

impl BeadPattern {
    /// The palette index at `(x, y)`, or `None` if out of bounds.
    ///
    /// Index arithmetic is done in `usize`. `x < width && y < height` returns
    /// `Some(cells[y * width + x])`; any out-of-bounds coordinate returns
    /// `None`.
    pub fn cell_at(&self, x: u32, y: u32) -> Option<u16> {
        if x >= self.width || y >= self.height {
            return None;
        }
        let idx = y as usize * self.width as usize + x as usize;
        self.cells.get(idx).and_then(|c| *c)
    }

    /// Whether the cell at row-major `pos` is an explicit empty bead (not a
    /// malformed/out-of-bounds index — those are not treated as empty).
    pub fn is_empty_at(&self, pos: usize) -> bool {
        matches!(self.cells.get(pos), Some(None))
    }
}

/// One row of per-color statistics derived from a [`BeadPattern`]: a palette
/// color's `code` / `name` and how many times it occurs in the pattern.
///
/// `count` is the number of times this color appears in `BeadPattern.cells`
/// (the count for one palette index); it is at most `width * height`. Produced
/// by [`crate::statistics::count_colors`] — a derived artifact, never stored on
/// `BeadPattern` (see M4-D1).
///
/// Derives `PartialEq` (for `assert_eq!` and golden comparison) but
/// deliberately **not** `Eq` — same choice as `PixelGrid` / `BeadPattern`
/// (design D8).
// ponytail: 序列化真相源本身、不立 DTO 镜像（规则 3 / M4-D1 反脱节）；只 Serialize 不 Deserialize（M6 只写不读）
#[derive(Debug, Clone, PartialEq, serde::Serialize)]
pub struct ColorStat {
    /// The palette color's stable code (from `palette.colors[index].code`).
    pub code: String,
    /// The palette color's human-readable name (from `palette.colors[index].name`).
    pub name: String,
    /// Occurrences of this color in `BeadPattern.cells`; at most `width * height`.
    pub count: u32,
}

#[cfg(test)]
mod tests {
    use super::*;

    // 5.6 — cell_at: row-major access and out-of-bounds -> None
    #[test]
    fn cell_at_rowmajor_and_oob() {
        // 3x2 pattern, cells laid out row-major.
        let pattern = BeadPattern {
            width: 3,
            height: 2,
            cells: vec![Some(10), Some(11), Some(12), Some(20), Some(21), Some(22)],
        };

        // in-bounds: cell_at(x, y) == cells[y * width + x]
        assert_eq!(pattern.cell_at(0, 0), Some(10));
        assert_eq!(pattern.cell_at(2, 0), Some(12));
        assert_eq!(pattern.cell_at(0, 1), Some(20));
        assert_eq!(pattern.cell_at(2, 1), Some(22));

        // out of bounds in x, y, or both -> None
        assert_eq!(pattern.cell_at(3, 0), None);
        assert_eq!(pattern.cell_at(0, 2), None);
        assert_eq!(pattern.cell_at(3, 2), None);
    }
}
