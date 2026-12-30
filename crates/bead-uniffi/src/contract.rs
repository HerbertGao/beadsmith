//! Shared mobile contract: bounds, defaults, and grid math reused by SwiftUI and
//! (later) Jetpack Compose. No platform dependencies.

/// Hard upper bound for pegboard border-ring count (matches Flutter `kMaxBorderRings`).
pub const MAX_BORDER_RINGS: u32 = 8;

/// Inclusive bounds for bead grid width/height (matches Flutter GeneratePage).
pub const GRID_MIN: u32 = 1;
pub const GRID_MAX: u32 = 1000;

/// Preset long-side bases before aspect locking (matches Flutter `_presetBases`).
pub const PRESET_BASES: [u32; 3] = [50, 80, 100];

pub const DEFAULT_PALETTE_ID: &str = "mard";

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct GridSize {
    pub width: u32,
    pub height: u32,
}

fn clamp_side(v: u32) -> u32 {
    v.clamp(GRID_MIN, GRID_MAX)
}

/// Fit a width×height pair to `aspect` (= width/height) with both sides in
/// `GRID_MIN..=GRID_MAX`, anchored to the user's edited `value`.
///
/// Port of Flutter `lockedGridPair` in `generate_page.dart`.
pub fn locked_grid_pair(value: u32, aspect: f64, value_is_width: bool) -> GridSize {
    let mut w = if value_is_width {
        value as f64
    } else {
        value as f64 * aspect
    };
    let mut h = if value_is_width {
        value as f64 / aspect
    } else {
        value as f64
    };
    let longest = w.max(h);
    if longest > GRID_MAX as f64 {
        w = w * GRID_MAX as f64 / longest;
        h = h * GRID_MAX as f64 / longest;
    }
    GridSize {
        width: clamp_side(w.round() as u32),
        height: clamp_side(h.round() as u32),
    }
}

/// Preset grid sizes for a crop aspect ratio (deduplicated, matches Flutter).
pub fn presets_for_aspect(aspect: f64) -> Vec<GridSize> {
    let mut seen = Vec::new();
    for base in PRESET_BASES {
        let h = clamp_side((base as f64 / aspect).round() as u32);
        let entry = GridSize {
            width: base,
            height: h,
        };
        if !seen.contains(&entry) {
            seen.push(entry);
        }
    }
    seen
}

pub fn validate_grid_dimensions(width: u32, height: u32) -> Result<(), String> {
    if !(GRID_MIN..=GRID_MAX).contains(&width) {
        return Err(format!(
            "width must be between {GRID_MIN} and {GRID_MAX}, got {width}"
        ));
    }
    if !(GRID_MIN..=GRID_MAX).contains(&height) {
        return Err(format!(
            "height must be between {GRID_MIN} and {GRID_MAX}, got {height}"
        ));
    }
    Ok(())
}

pub fn clamp_border_rings(k: u32) -> u32 {
    k.clamp(0, MAX_BORDER_RINGS)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn locked_pair_scales_down_when_overflow() {
        let g = locked_grid_pair(100, 0.5, true);
        assert_eq!(g.width, 100);
        assert_eq!(g.height, 200);
        let tall = locked_grid_pair(800, 0.25, true);
        assert!(tall.width <= GRID_MAX && tall.height <= GRID_MAX);
        assert!(tall.width < 800);
    }
}
