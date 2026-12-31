//! Cartoon-mode downsampling: contrast-aware **outline expansion** (PixelOE-style)
//! then per-cell color from expanded ink or dominant-cluster weighted **median**.
//! Secondary-cluster line/highlight pickup when a contrasting cluster is large enough.

use ::image::{RgbImage, RgbaImage};

use super::cartoon_outline::contrast_aware_outline_expand;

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
fn quant_coords(key: u32) -> (i32, i32, i32) {
    let b = (key & 0x1f) as i32;
    let g = ((key >> 5) & 0x1f) as i32;
    let r = ((key >> 10) & 0x1f) as i32;
    (r, g, b)
}

#[inline]
fn bins_adjacent(a: u32, b: u32) -> bool {
    let (ar, ag, ab) = quant_coords(a);
    let (br, bg, bb) = quant_coords(b);
    (ar - br).abs() <= 1 && (ag - bg).abs() <= 1 && (ab - bb).abs() <= 1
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

/// Minimum squared RGB distance between base and a secondary detail cluster.
const DETAIL_CONTRAST_DIST_SQ: u32 = 2_000;
/// Secondary cluster must reach this permille of cell mass to replace the base.
const LINE_MIN_PERMILLE: u32 = 150;
const HIGHLIGHT_MIN_PERMILLE: u32 = 120;
const LINE_LUMA_BELOW: u32 = 36;
const HIGHLIGHT_LUMA_ABOVE: u32 = 28;
/// When the dominant cluster spans multiple luminances, trim outliers beyond this luma delta.
const DOMINANT_LUMA_TRIM: u32 = 26;
/// Expanded-outline pixels need this permille of cell mass to drive the cell color.
const OUTLINE_MIN_PERMILLE: u32 = 200;
const OUTLINE_PRIO_FLOOR: u32 = 112;
const OUTLINE_LUMA_DELTA: u32 = 28;
/// Secondary must be ≤ this share of the dominant mass when flipping bright glyphs or highlights.
const SECONDARY_MAX_DOM_SHARE_PERMILLE: u32 = 720;
/// On very dark dominant fills, highlights flip more easily — use a tighter cap than mid-tones.
const HIGHLIGHT_DARK_BASE_LUMA: u32 = 55;
const HIGHLIGHT_DARK_BASE_MAX_DOM_SHARE_PERMILLE: u32 = 600;

/// Upper weighted median (deterministic tie: first channel value that crosses half mass).
fn weighted_median(values: &[(u8, u64)]) -> u8 {
    if values.is_empty() {
        return 0;
    }
    let mut sorted = values.to_vec();
    sorted.sort_unstable_by_key(|v| v.0);
    let total: u64 = sorted.iter().map(|(_, w)| w).sum();
    let target = total.div_ceil(2);
    let mut acc = 0u64;
    for &(val, w) in &sorted {
        acc += w;
        if acc >= target {
            return val;
        }
    }
    sorted.last().expect("non-empty").0
}

fn weight_of_key(bins: &[(u32, u64)], k: u32) -> u64 {
    bins.iter()
        .find(|&&(bk, _)| bk == k)
        .map(|&(_, w)| w)
        .unwrap_or(0)
}

/// All occupied quant bins grouped into connected components, descending by mass.
fn quant_components(bins: &[(u32, u64)]) -> Vec<(Vec<u32>, u64)> {
    let mut keys: Vec<u32> = bins.iter().map(|&(k, _)| k).collect();
    keys.sort_unstable();
    keys.dedup();

    let mut visited = vec![false; keys.len()];
    let mut components: Vec<(Vec<u32>, u64)> = Vec::new();

    for start in 0..keys.len() {
        if visited[start] {
            continue;
        }
        let mut stack = vec![start];
        visited[start] = true;
        let mut component = Vec::new();
        let mut mass = 0u64;
        while let Some(idx) = stack.pop() {
            let k = keys[idx];
            component.push(k);
            mass += weight_of_key(bins, k);
            for (j, &nk) in keys.iter().enumerate() {
                if visited[j] || !bins_adjacent(k, nk) {
                    continue;
                }
                visited[j] = true;
                stack.push(j);
            }
        }
        component.sort_unstable();
        components.push((component, mass));
    }

    components.sort_by(|a, b| {
        b.1.cmp(&a.1)
            .then_with(|| a.0.iter().min().cmp(&b.0.iter().min()))
    });
    components
}

type CellSample = ([u8; 3], u32, u32);

fn median_for_cluster(
    samples: &[CellSample],
    cluster: &std::collections::BTreeSet<u32>,
) -> [u8; 3] {
    let mut rs: Vec<(u8, u64)> = Vec::new();
    let mut gs: Vec<(u8, u64)> = Vec::new();
    let mut bs: Vec<(u8, u64)> = Vec::new();
    for &(rgb, w, _) in samples {
        if !cluster.contains(&quant_key(rgb)) {
            continue;
        }
        let w64 = w as u64;
        rs.push((rgb[0], w64));
        gs.push((rgb[1], w64));
        bs.push((rgb[2], w64));
    }
    if rs.is_empty() {
        return [0, 0, 0];
    }
    [
        weighted_median(&rs),
        weighted_median(&gs),
        weighted_median(&bs),
    ]
}

/// Dominant-cluster median with a luma trim so weak stubble/haze bins do not muddy flat skin.
fn dominant_cluster_median(
    samples: &[CellSample],
    cluster: &std::collections::BTreeSet<u32>,
) -> [u8; 3] {
    let rough = median_for_cluster(samples, cluster);
    let center_l = luma(rough);
    let mut rs: Vec<(u8, u64)> = Vec::new();
    let mut gs: Vec<(u8, u64)> = Vec::new();
    let mut bs: Vec<(u8, u64)> = Vec::new();
    for &(rgb, w, _) in samples {
        if !cluster.contains(&quant_key(rgb)) {
            continue;
        }
        if luma(rgb).abs_diff(center_l) > DOMINANT_LUMA_TRIM {
            continue;
        }
        let w64 = w as u64;
        rs.push((rgb[0], w64));
        gs.push((rgb[1], w64));
        bs.push((rgb[2], w64));
    }
    if rs.is_empty() {
        return rough;
    }
    [
        weighted_median(&rs),
        weighted_median(&gs),
        weighted_median(&bs),
    ]
}

#[inline]
fn meets_permille(cluster_w: u64, total_weight: u64, permille: u32) -> bool {
    cluster_w.saturating_mul(1000) >= total_weight.saturating_mul(permille as u64)
}

/// Fold per-pixel samples into one representative RGB for a bead cell.
fn summarize_cell(samples: &[CellSample]) -> [u8; 3] {
    if samples.is_empty() {
        return [0, 0, 0];
    }
    let total_weight: u64 = samples.iter().map(|&(_, w, _)| w as u64).sum();
    if total_weight == 0 {
        return [0, 0, 0];
    }

    let mut outline_w: u64 = 0;
    let mut outline_rs: Vec<(u8, u64)> = Vec::new();
    let mut outline_gs: Vec<(u8, u64)> = Vec::new();
    let mut outline_bs: Vec<(u8, u64)> = Vec::new();
    for &(rgb, w, prio) in samples {
        if prio < OUTLINE_PRIO_FLOOR {
            continue;
        }
        let w64 = w as u64;
        outline_w += w64;
        outline_rs.push((rgb[0], w64));
        outline_gs.push((rgb[1], w64));
        outline_bs.push((rgb[2], w64));
    }

    let mut bins: Vec<(u32, u64)> = Vec::new();
    for &(rgb, w, _) in samples {
        let key = quant_key(rgb);
        let w64 = w as u64;
        if let Some(entry) = bins.iter_mut().find(|e| e.0 == key) {
            entry.1 += w64;
        } else {
            bins.push((key, w64));
        }
    }

    let components = quant_components(&bins);
    let (dom_keys, dom_w) = components
        .first()
        .map(|(k, w)| (k.clone(), *w))
        .unwrap_or_default();
    let dom_set: std::collections::BTreeSet<u32> = dom_keys.into_iter().collect();
    let base = dominant_cluster_median(samples, &dom_set);
    let base_luma = luma(base);

    if outline_w > 0 && meets_permille(outline_w, total_weight, OUTLINE_MIN_PERMILLE) {
        let ol = [
            weighted_median(&outline_rs),
            weighted_median(&outline_gs),
            weighted_median(&outline_bs),
        ];
        if rgb_dist_sq(ol, base) >= DETAIL_CONTRAST_DIST_SQ
            && base_luma.abs_diff(luma(ol)) >= OUTLINE_LUMA_DELTA
        {
            return ol;
        }
    }

    let mut best_line: Option<([u8; 3], u64)> = None;
    let mut best_hi: Option<([u8; 3], u64)> = None;

    for (keys, mass) in components.into_iter().skip(1) {
        if mass == 0 || mass >= dom_w {
            continue;
        }
        let set: std::collections::BTreeSet<u32> = keys.into_iter().collect();
        let rgb = median_for_cluster(samples, &set);
        if rgb_dist_sq(rgb, base) < DETAIL_CONTRAST_DIST_SQ {
            continue;
        }
        let lu = luma(rgb);
        let bright_glyph = base_luma > 240;
        let line_share_ok = !bright_glyph
            || mass.saturating_mul(1000)
                <= dom_w.saturating_mul(SECONDARY_MAX_DOM_SHARE_PERMILLE as u64);
        if base_luma > lu + LINE_LUMA_BELOW
            && line_share_ok
            && meets_permille(mass, total_weight, LINE_MIN_PERMILLE)
        {
            let replace = match best_line {
                None => true,
                Some((prev_rgb, prev_w)) => {
                    mass > prev_w || (mass == prev_w && lu < luma(prev_rgb))
                }
            };
            if replace {
                best_line = Some((rgb, mass));
            }
        } else if lu > base_luma + HIGHLIGHT_LUMA_ABOVE {
            let highlight_share_cap = if base_luma < HIGHLIGHT_DARK_BASE_LUMA {
                HIGHLIGHT_DARK_BASE_MAX_DOM_SHARE_PERMILLE
            } else {
                SECONDARY_MAX_DOM_SHARE_PERMILLE
            };
            if mass.saturating_mul(1000) > dom_w.saturating_mul(highlight_share_cap as u64)
                || !meets_permille(mass, total_weight, HIGHLIGHT_MIN_PERMILLE)
            {
                continue;
            }
            let replace = match best_hi {
                None => true,
                Some((prev_rgb, prev_w)) => {
                    mass > prev_w || (mass == prev_w && lu > luma(prev_rgb))
                }
            };
            if replace {
                best_hi = Some((rgb, mass));
            }
        }
    }

    if let Some((line_rgb, _)) = best_line {
        return line_rgb;
    }
    if let Some((hi_rgb, _)) = best_hi {
        return hi_rgb;
    }
    base
}

fn rgba_to_rgb_for_outline(src: &RgbaImage) -> RgbImage {
    let mut out = RgbImage::new(src.width(), src.height());
    for y in 0..src.height() {
        for x in 0..src.width() {
            let c = src.get_pixel(x, y).0;
            let rgb = if c[3] == 0 {
                [0, 0, 0]
            } else {
                rgb_for_alpha_match(c[0], c[1], c[2], c[3])
            };
            out.put_pixel(x, y, ::image::Rgb(rgb));
        }
    }
    out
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

/// Slight center emphasis so ink at cell borders does not thicken entire cells.
#[inline]
fn sample_weight(x: u32, y: u32, x0: u32, y0: u32, x1: u32, y1: u32) -> u32 {
    let w = x1.saturating_sub(x0).max(1);
    let h = y1.saturating_sub(y0).max(1);
    let lx = x.saturating_sub(x0);
    let ly = y.saturating_sub(y0);
    // Inner half of the source cell, centered (avoids side bias on 2–3px cells).
    let in_center_x = if w <= 2 {
        true
    } else {
        let inner_w = w / 2;
        let x_start = (w - inner_w) / 2;
        lx >= x_start && lx < x_start + inner_w
    };
    let in_center_y = if h <= 2 {
        true
    } else {
        let inner_h = h / 2;
        let y_start = (h - inner_h) / 2;
        ly >= y_start && ly < y_start + inner_h
    };
    if in_center_x && in_center_y {
        2
    } else {
        1
    }
}

fn cartoon_grid_rgb(src: &RgbImage, width: u32, height: u32) -> PixelGrid {
    let w = width as usize;
    let h = height as usize;
    let sx = src.width() as f32 / width as f32;
    let sy = src.height() as f32 / height as f32;
    let cell_px = sx.max(sy);
    let maps = contrast_aware_outline_expand(src, cell_px);
    let mut pixels = vec![[0u8; 3]; w * h];
    let mut samples_buf: Vec<CellSample> = Vec::new();

    for j in 0..h {
        for i in 0..w {
            let (x0, y0, x1, y1) = cell_bounds(i, j, sx, sy, src.width(), src.height());
            samples_buf.clear();
            for y in y0..y1 {
                for x in x0..x1 {
                    let idx = (y * src.width() + x) as usize;
                    let prio = maps.detail_priority[idx] as u32;
                    let p = if prio >= OUTLINE_PRIO_FLOOR {
                        maps.expanded.get_pixel(x, y).0
                    } else {
                        src.get_pixel(x, y).0
                    };
                    let weight = sample_weight(x, y, x0, y0, x1, y1);
                    samples_buf.push((p, weight, prio));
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
    let cell_px = sx.max(sy);
    let opaque_rgb = rgba_to_rgb_for_outline(src);
    let maps = contrast_aware_outline_expand(&opaque_rgb, cell_px);
    let mut pixels = vec![[0u8; 3]; w * h];
    let mut alphas = vec![0u8; w * h];
    let mut samples_buf: Vec<CellSample> = Vec::new();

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
                    let weight = (p[3] as u32).saturating_mul(sample_weight(x, y, x0, y0, x1, y1));
                    let idx = (y * opaque_rgb.width() + x) as usize;
                    let prio = maps.detail_priority[idx] as u32;
                    let rgb = if prio >= OUTLINE_PRIO_FLOOR {
                        maps.expanded.get_pixel(x, y).0
                    } else {
                        opaque_rgb.get_pixel(x, y).0
                    };
                    samples_buf.push((rgb, weight.max(1), prio));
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

/// Decode, center-crop, and build a cartoon mode `PixelGrid` at `width×height`.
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

    #[inline]
    fn test_luma(rgb: [u8; 3]) -> u32 {
        luma(rgb)
    }

    #[test]
    fn minority_line_mass_uses_dominant_cluster_median() {
        let mut samples = Vec::new();
        for _ in 0..90 {
            samples.push(([240, 200, 180], 1, 0));
        }
        for _ in 0..10 {
            samples.push(([10, 10, 10], 1, 0));
        }
        let rgb = summarize_cell(&samples);
        assert!(
            test_luma(rgb) > 80,
            "skin cluster median should win, got {rgb:?}"
        );
    }

    #[test]
    fn adjacent_bins_merge_for_median() {
        let mut samples = Vec::new();
        for _ in 0..50 {
            samples.push(([240, 200, 180], 1, 0));
        }
        for _ in 0..50 {
            samples.push(([232, 192, 172], 1, 0));
        }
        let rgb = summarize_cell(&samples);
        assert!(
            rgb[0] >= 232 && rgb[0] <= 240,
            "merged cluster median expected near skin, got {rgb:?}"
        );
    }

    #[test]
    fn single_outlier_does_not_paint_cell() {
        let mut samples = Vec::new();
        for _ in 0..49 {
            samples.push(([240, 200, 180], 1, 0));
        }
        samples.push(([10, 10, 10], 1, 0));
        let rgb = summarize_cell(&samples);
        assert!(
            test_luma(rgb) > 80,
            "one line pixel must not pull median, got {rgb:?}"
        );
    }

    #[test]
    fn coherent_line_cluster_can_win_cell() {
        let mut samples = Vec::new();
        for _ in 0..70 {
            samples.push(([240, 200, 180], 1, 0));
        }
        for _ in 0..30 {
            samples.push(([8, 8, 8], 1, 0));
        }
        let rgb = summarize_cell(&samples);
        assert!(
            test_luma(rgb) < 40,
            "30% coherent ink cluster should win, got {rgb:?}"
        );
    }

    #[test]
    fn dominant_ink_not_replaced_by_lighter_secondary() {
        let mut samples = Vec::new();
        for _ in 0..55 {
            samples.push(([8, 8, 8], 1, 0));
        }
        for _ in 0..45 {
            samples.push(([250, 250, 250], 1, 0));
        }
        let rgb = summarize_cell(&samples);
        assert!(
            test_luma(rgb) < 40,
            "ink-dominant cell should stay dark, got {rgb:?}"
        );
    }

    #[test]
    fn near_majority_ink_line_still_wins_without_highlight_share_cap() {
        let mut samples = Vec::new();
        for _ in 0..52 {
            samples.push(([240, 200, 180], 1, 0));
        }
        for _ in 0..48 {
            samples.push(([8, 8, 8], 1, 0));
        }
        let rgb = summarize_cell(&samples);
        assert!(
            test_luma(rgb) < 40,
            "coherent ink near parity with fill should still paint, got {rgb:?}"
        );
    }

    #[test]
    fn sample_weight_is_symmetric_in_two_pixel_cell() {
        let (x0, y0, x1, y1) = (0u32, 0, 2, 1);
        assert_eq!(sample_weight(0, 0, x0, y0, x1, y1), 2);
        assert_eq!(sample_weight(1, 0, x0, y0, x1, y1), 2);
    }

    #[test]
    fn white_highlight_on_very_dark_fill_can_win() {
        let mut samples = Vec::new();
        for _ in 0..80 {
            samples.push(([35, 28, 22], 1, 0));
        }
        for _ in 0..20 {
            samples.push(([250, 248, 245], 1, 0));
        }
        let rgb = summarize_cell(&samples);
        assert!(
            test_luma(rgb) > 200,
            "20% white highlight on dark fill should paint, got {rgb:?}"
        );
    }

    #[test]
    fn highlight_cluster_picks_light_secondary() {
        let mut samples = Vec::new();
        for _ in 0..75 {
            samples.push(([140, 20, 20], 1, 0));
        }
        for _ in 0..25 {
            samples.push(([250, 245, 240], 1, 0));
        }
        let rgb = summarize_cell(&samples);
        assert!(
            test_luma(rgb) > 200,
            "25% highlight cluster should win on red field, got {rgb:?}"
        );
    }
}
