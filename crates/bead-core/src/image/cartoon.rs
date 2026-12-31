//! Cartoon-mode downsampling: per-cell **dominant** foreground color with
//! optional replacement by a high-contrast line or highlight cluster when it
//! occupies enough of the cell. Avoids resize filters that blend ink lines into
//! skin tones.

use ::image::{RgbImage, RgbaImage};

use super::{
    crop_center, crop_center_rgba, decode_dynamic, image_has_transparency, rgb_for_alpha_match,
};
use crate::models::PixelGrid;
use crate::BeadError;

/// Quantize an RGB triplet to a small bin key (5 bits per channel).
#[inline]
fn quant_key(rgb: [u8; 3]) -> u32 {
    let (r, g, b) = (rgb[0], rgb[1], rgb[2]);
    ((r >> 3) as u32) << 10 | ((g >> 3) as u32) << 5 | ((b >> 3) as u32)
}

#[inline]
fn rgb_dist_sq(a: [u8; 3], b: [u8; 3]) -> u32 {
    let dr = a[0] as i32 - b[0] as i32;
    let dg = a[1] as i32 - b[1] as i32;
    let db = a[2] as i32 - b[2] as i32;
    (dr * dr + dg * dg + db * db) as u32
}

#[inline]
fn luma(rgb: [u8; 3]) -> u32 {
    (77 * rgb[0] as u32 + 150 * rgb[1] as u32 + 29 * rgb[2] as u32) >> 8
}

/// Minimum squared RGB distance between dominant and a detail candidate.
const DETAIL_CONTRAST_DIST_SQ: u32 = 2_000;
/// Detail cluster must be at least this many permille of weighted cell mass.
const LINE_MIN_PERMILLE: u32 = 80;
const HIGHLIGHT_MIN_PERMILLE: u32 = 60;
/// Luma separation from the dominant color's luma to qualify as line/highlight.
const LINE_LUMA_BELOW: u32 = 36;
const HIGHLIGHT_LUMA_ABOVE: u32 = 28;

/// Fold per-pixel samples into one representative RGB for a bead cell.
fn summarize_cell(samples: &[([u8; 3], u32)]) -> [u8; 3] {
    if samples.is_empty() {
        return [0, 0, 0];
    }
    let total_weight: u64 = samples.iter().map(|&(_, w)| w as u64).sum();
    if total_weight == 0 {
        return [0, 0, 0];
    }

    // Dominant quantized bin by weighted vote.
    let mut bins: Vec<(u32, u64, u64, u64, u64)> = Vec::new(); // key, weight, r, g, b sums
    for &(rgb, w) in samples {
        let key = quant_key(rgb);
        let w64 = w as u64;
        if let Some(entry) = bins.iter_mut().find(|e| e.0 == key) {
            entry.1 += w64;
            entry.2 += rgb[0] as u64 * w64;
            entry.3 += rgb[1] as u64 * w64;
            entry.4 += rgb[2] as u64 * w64;
        } else {
            bins.push((
                key,
                w64,
                rgb[0] as u64 * w64,
                rgb[1] as u64 * w64,
                rgb[2] as u64 * w64,
            ));
        }
    }
    bins.sort_unstable_by_key(|e| e.0);
    let dominant = bins
        .iter()
        .max_by(|a, b| a.1.cmp(&b.1).then_with(|| a.0.cmp(&b.0)))
        .expect("non-empty bins");
    let dominant_rgb = [
        (dominant.2 / dominant.1) as u8,
        (dominant.3 / dominant.1) as u8,
        (dominant.4 / dominant.1) as u8,
    ];
    let dom_luma = luma(dominant_rgb);

    let mut line_w: u64 = 0;
    let mut line_r: u64 = 0;
    let mut line_g: u64 = 0;
    let mut line_b: u64 = 0;
    let mut hi_w: u64 = 0;
    let mut hi_r: u64 = 0;
    let mut hi_g: u64 = 0;
    let mut hi_b: u64 = 0;

    for &(rgb, w) in samples {
        let w64 = w as u64;
        let dl = rgb_dist_sq(rgb, dominant_rgb);
        if dl < DETAIL_CONTRAST_DIST_SQ {
            continue;
        }
        let lu = luma(rgb);
        if dom_luma > lu + LINE_LUMA_BELOW {
            line_w += w64;
            line_r += rgb[0] as u64 * w64;
            line_g += rgb[1] as u64 * w64;
            line_b += rgb[2] as u64 * w64;
        } else if lu > dom_luma + HIGHLIGHT_LUMA_ABOVE {
            hi_w += w64;
            hi_r += rgb[0] as u64 * w64;
            hi_g += rgb[1] as u64 * w64;
            hi_b += rgb[2] as u64 * w64;
        }
    }

    // Integer share test (no floor on threshold): avoids `total*permille/1000 == 0`
    // on small cells accepting a single contrasting pixel.
    let meets_permille = |cluster_w: u64, permille: u32| {
        cluster_w.saturating_mul(1000) >= total_weight.saturating_mul(permille as u64)
    };
    if line_w > 0 && meets_permille(line_w, LINE_MIN_PERMILLE) {
        return [
            (line_r / line_w) as u8,
            (line_g / line_w) as u8,
            (line_b / line_w) as u8,
        ];
    }
    if hi_w > 0 && meets_permille(hi_w, HIGHLIGHT_MIN_PERMILLE) {
        return [
            (hi_r / hi_w) as u8,
            (hi_g / hi_w) as u8,
            (hi_b / hi_w) as u8,
        ];
    }

    dominant_rgb
}

fn cell_bounds(
    i: usize,
    j: usize,
    sx: f32,
    sy: f32,
    big_w: u32,
    big_h: u32,
) -> (u32, u32, u32, u32) {
    let x0 = (i as f32 * sx) as u32;
    let y0 = (j as f32 * sy) as u32;
    let x1 = (((i + 1) as f32) * sx).ceil() as u32;
    let y1 = (((j + 1) as f32) * sy).ceil() as u32;
    (x0, y0, x1.min(big_w), y1.min(big_h))
}

fn cartoon_grid_rgb(src: &RgbImage, width: u32, height: u32) -> PixelGrid {
    let w = width as usize;
    let h = height as usize;
    let sx = src.width() as f32 / width as f32;
    let sy = src.height() as f32 / height as f32;
    let mut pixels = vec![[0u8; 3]; w * h];
    let mut samples_buf: Vec<([u8; 3], u32)> = Vec::new();

    for j in 0..h {
        for i in 0..w {
            let (x0, y0, x1, y1) = cell_bounds(i, j, sx, sy, src.width(), src.height());
            samples_buf.clear();
            for y in y0..y1 {
                for x in x0..x1 {
                    let p = src.get_pixel(x, y).0;
                    samples_buf.push((p, 1));
                }
            }
            pixels[j * w + i] = summarize_cell(&samples_buf);
        }
    }

    PixelGrid {
        width,
        height,
        pixels,
        alphas: vec![],
    }
}

fn cartoon_grid_rgba(src: &RgbaImage, width: u32, height: u32) -> PixelGrid {
    let w = width as usize;
    let h = height as usize;
    let sx = src.width() as f32 / width as f32;
    let sy = src.height() as f32 / height as f32;
    let mut pixels = vec![[0u8; 3]; w * h];
    let mut alphas = vec![0u8; w * h];
    let mut samples_buf: Vec<([u8; 3], u32)> = Vec::new();

    for j in 0..h {
        for i in 0..w {
            let (x0, y0, x1, y1) = cell_bounds(i, j, sx, sy, src.width(), src.height());
            samples_buf.clear();
            let mut alpha_sum = 0u64;
            let mut alpha_count = 0u32;
            for y in y0..y1 {
                for x in x0..x1 {
                    let p = src.get_pixel(x, y).0;
                    alpha_sum += p[3] as u64;
                    alpha_count += 1;
                    if p[3] == 0 {
                        continue;
                    }
                    let rgb = rgb_for_alpha_match(p[0], p[1], p[2], p[3]);
                    let weight = p[3] as u32;
                    samples_buf.push((rgb, weight));
                }
            }
            let idx = j * w + i;
            alphas[idx] = if alpha_count == 0 {
                0
            } else {
                (alpha_sum / alpha_count as u64).min(255) as u8
            };
            pixels[idx] = summarize_cell(&samples_buf);
        }
    }

    PixelGrid {
        width,
        height,
        pixels,
        alphas,
    }
}

/// Decode, center-crop, and build a cartoon-mode `PixelGrid` at `width×height`.
pub fn image_to_cartoon_grid(
    bytes: &[u8],
    width: u32,
    height: u32,
) -> Result<PixelGrid, BeadError> {
    if width == 0 {
        return Err(BeadError::InvalidImage {
            reason: "target width is 0".to_string(),
        });
    }
    if height == 0 {
        return Err(BeadError::InvalidImage {
            reason: "target height is 0".to_string(),
        });
    }

    let dynamic = decode_dynamic(bytes)?;
    if image_has_transparency(&dynamic) {
        let rgba = dynamic.into_rgba8();
        let cropped = crop_center_rgba(&rgba, width, height)?;
        Ok(cartoon_grid_rgba(&cropped, width, height))
    } else {
        let rgb = dynamic.into_rgb8();
        let cropped = crop_center(&rgb, width, height)?;
        Ok(cartoon_grid_rgb(&cropped, width, height))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn dominant_beats_average_on_mixed_line_and_fill() {
        // Mostly skin-colored pixels with a thin black stripe: dominant is skin,
        // but enough dark line mass triggers line fill.
        let mut samples = Vec::new();
        for _ in 0..90 {
            samples.push(([240, 200, 180], 1));
        }
        for _ in 0..10 {
            samples.push(([10, 10, 10], 1));
        }
        let rgb = summarize_cell(&samples);
        assert!(luma(rgb) < 80, "line cluster should win, got {rgb:?}");
    }

    #[test]
    fn sparse_line_pixel_does_not_win_without_permille_share() {
        let mut samples = Vec::new();
        for _ in 0..49 {
            samples.push(([240, 200, 180], 1));
        }
        samples.push(([10, 10, 10], 1));
        let rgb = summarize_cell(&samples);
        assert!(
            luma(rgb) > 80,
            "one line pixel must not repaint cell, got {rgb:?}"
        );
    }

    #[test]
    fn highlight_cluster_can_win() {
        let mut samples = Vec::new();
        for _ in 0..92 {
            samples.push(([80, 80, 120], 1));
        }
        for _ in 0..8 {
            samples.push(([250, 250, 255], 1));
        }
        let rgb = summarize_cell(&samples);
        assert!(rgb[0] > 200, "highlight should win, got {rgb:?}");
    }
}
