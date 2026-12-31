//! Opaque patterns must keep RGB preview bytes stable (arm64 golden gate).

use super::*;
use crate::models::BeadPattern;
use crate::palette::{Palette, PaletteColor};

fn tiny_palette() -> Palette {
    Palette {
        brand: "T".to_string(),
        colors: vec![
            PaletteColor {
                code: "A".to_string(),
                name: "A".to_string(),
                rgb: [10, 20, 30],
            },
            PaletteColor {
                code: "B".to_string(),
                name: "B".to_string(),
                rgb: [40, 50, 60],
            },
        ],
    }
}

#[test]
fn opaque_preview_is_rgb_png_not_rgba() {
    let grid = BeadPattern {
        width: 2,
        height: 1,
        cells: vec![Some(0), Some(1)],
    };
    let opts = RenderOptions::default();
    let bytes = render_preview(&grid, &tiny_palette(), &opts).expect("preview");
    // PNG IHDR color type byte (offset 25: after 8-byte sig + chunk header + w/h/bit depth).
    assert_eq!(
        bytes[25], 2,
        "opaque preview must stay 8-bit RGB for golden stability"
    );
}

#[test]
fn empty_cell_preview_is_rgba_png() {
    let grid = BeadPattern {
        width: 2,
        height: 1,
        cells: vec![Some(0), None],
    };
    let opts = RenderOptions::default();
    let bytes = render_preview(&grid, &tiny_palette(), &opts).expect("preview");
    assert_eq!(bytes[25], 6, "preview with empty cells must be RGBA");
}
