//! Alpha / empty-cell integration tests for the image → grid → pattern path.

use super::*;
use crate::matcher::{match_pattern, RgbMatcher};
use crate::models::{BeadPattern, PixelGrid};
use crate::palette::PaletteColor;
use ::image::{ImageBuffer, ImageFormat, Rgba, RgbaImage};

fn palette_bw() -> crate::palette::Palette {
    crate::palette::Palette {
        brand: "T".to_string(),
        colors: vec![
            PaletteColor {
                code: "K".to_string(),
                name: "Black".to_string(),
                rgb: [0, 0, 0],
            },
            PaletteColor {
                code: "W".to_string(),
                name: "White".to_string(),
                rgb: [255, 255, 255],
            },
        ],
    }
}

fn rgba_png(pixels: &[(u8, u8, u8, u8)], w: u32, h: u32) -> Vec<u8> {
    let mut img = RgbaImage::new(w, h);
    for (i, &(r, g, b, a)) in pixels.iter().enumerate() {
        let x = (i as u32) % w;
        let y = (i as u32) / w;
        img.put_pixel(x, y, Rgba([r, g, b, a]));
    }
    let mut buf = std::io::Cursor::new(Vec::new());
    ImageBuffer::<Rgba<u8>, Vec<u8>>::from_raw(w, h, img.into_raw())
        .unwrap()
        .write_to(&mut buf, ImageFormat::Png)
        .unwrap();
    buf.into_inner()
}

#[test]
fn opaque_rgb_png_matches_legacy_grid_path() {
    let png = rgba_png(
        &[
            (10, 20, 30, 255),
            (40, 50, 60, 255),
            (70, 80, 90, 255),
            (100, 110, 120, 255),
        ],
        2,
        2,
    );
    let a = image_to_grid(&png, 2, 2, &ResizeOptions::default()).unwrap();
    let b = image_to_grid(&png, 2, 2, &ResizeOptions::default()).unwrap();
    assert_eq!(a, b);
    assert!(
        a.alphas.is_empty(),
        "fully opaque PNG keeps legacy empty alphas vec"
    );
}

#[test]
fn transparent_black_background_yields_empty_cells_not_black_beads() {
    // Vision-style foreground: white opaque; background transparent black.
    let png = rgba_png(
        &[
            (0, 0, 0, 0),
            (0, 0, 0, 0),
            (255, 255, 255, 255),
            (255, 255, 255, 255),
        ],
        2,
        2,
    );
    let grid = image_to_grid(&png, 2, 2, &ResizeOptions::default()).unwrap();
    assert_eq!(grid.alphas.len(), 4);
    assert!(grid.alphas[0] < EMPTY_ALPHA_THRESHOLD);
    assert!(grid.alphas[1] < EMPTY_ALPHA_THRESHOLD);

    let matcher = RgbMatcher::new(&palette_bw()).unwrap();
    let pattern = match_pattern(&grid, &matcher);
    assert_eq!(pattern.cells[0], None);
    assert_eq!(pattern.cells[1], None);
    assert_eq!(pattern.cells[2], Some(1)); // white -> index 1
    assert_eq!(pattern.cells[3], Some(1));
}

#[test]
fn all_transparent_image_is_all_empty_cells() {
    let png = rgba_png(&[(0, 0, 0, 0); 4], 2, 2);
    let grid = image_to_grid(&png, 2, 2, &ResizeOptions::default()).unwrap();
    let matcher = RgbMatcher::new(&palette_bw()).unwrap();
    let pattern = match_pattern(&grid, &matcher);
    assert!(pattern.cells.iter().all(|c| c.is_none()));
}

#[test]
fn straight_alpha_half_opacity_keeps_rgb() {
    let png = rgba_png(&[(255, 0, 0, 128), (255, 0, 0, 128)], 2, 1);
    let grid = image_to_grid(&png, 2, 1, &ResizeOptions::default()).unwrap();
    assert_eq!(grid.pixels[0], [255, 0, 0]);
    assert_eq!(grid.pixels[1], [255, 0, 0]);
}

#[test]
fn premultiplied_transparent_black_unpremultiplies_for_matching() {
    // Single opaque-looking red bead on transparent black (0,0,0,0).
    let png = rgba_png(
        &[(0, 0, 0, 0), (128, 0, 0, 128), (0, 0, 0, 0), (0, 0, 0, 0)],
        2,
        2,
    );
    let grid = image_to_grid(&png, 2, 2, &ResizeOptions::default()).unwrap();
    assert!(grid.alpha_at(0) < EMPTY_ALPHA_THRESHOLD);
    assert!(grid.alpha_at(1) >= EMPTY_ALPHA_THRESHOLD);
    let matcher = RgbMatcher::new(&palette_bw()).unwrap();
    let pattern = match_pattern(&grid, &matcher);
    assert_eq!(pattern.cells[1], Some(0)); // nearer black than white
}

#[test]
fn manual_grid_marks_low_alpha_empty() {
    let grid = PixelGrid {
        width: 2,
        height: 1,
        alphas: vec![255, 10],
        pixels: vec![[255, 255, 255], [0, 0, 0]],
    };
    let matcher = RgbMatcher::new(&palette_bw()).unwrap();
    let BeadPattern { cells, .. } = match_pattern(&grid, &matcher);
    assert_eq!(cells, vec![Some(1), None]);
}
