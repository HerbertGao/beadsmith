//! Cartoon-mode downsampling: per-cell color from the **dominant quantized cluster**
//! (adjacent 5-bit bins merged), using the cluster's weighted **median** RGB.
//! Avoids resize filters that blend ink lines into skin tones.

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

/// Find connected components of occupied quant bins (26-neighborhood in quant space).
fn dominant_cluster_keys(bins: &[(u32, u64)]) -> Vec<u32> {
    let mut keys: Vec<u32> = bins.iter().map(|&(k, _)| k).collect();
    keys.sort_unstable();
    keys.dedup();

    let mut visited = vec![false; keys.len()];
    let mut best_component: Vec<u32> = Vec::new();
    let mut best_weight = 0u64;
    let mut best_seed = u32::MAX;

    let weight_of = |k: u32| -> u64 {
        bins.iter()
            .find(|&&(bk, _)| bk == k)
            .map(|&(_, w)| w)
            .unwrap_or(0)
    };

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
            mass += weight_of(k);
            for (j, &nk) in keys.iter().enumerate() {
                if visited[j] || !bins_adjacent(k, nk) {
                    continue;
                }
                visited[j] = true;
                stack.push(j);
            }
        }
        let seed = *component.iter().min().expect("non-empty component");
        let better = mass > best_weight || (mass == best_weight && seed < best_seed);
        if better {
            best_weight = mass;
            best_seed = seed;
            best_component = component;
        }
    }

    best_component.sort_unstable();
    best_component
}

/// Fold per-pixel samples into one representative RGB for a bead cell.
fn summarize_cell(samples: &[([u8; 3], u32)]) -> [u8; 3] {
    if samples.is_empty() {
        return [0, 0, 0];
    }
    let total_weight: u64 = samples.iter().map(|&(_, w)| w as u64).sum();
    if total_weight == 0 {
        return [0, 0, 0];
    }

    let mut bins: Vec<(u32, u64)> = Vec::new();
    for &(rgb, w) in samples {
        let key = quant_key(rgb);
        let w64 = w as u64;
        if let Some(entry) = bins.iter_mut().find(|e| e.0 == key) {
            entry.1 += w64;
        } else {
            bins.push((key, w64));
        }
    }

    let cluster: std::collections::BTreeSet<u32> =
        dominant_cluster_keys(&bins).into_iter().collect();

    let mut rs: Vec<(u8, u64)> = Vec::new();
    let mut gs: Vec<(u8, u64)> = Vec::new();
    let mut bs: Vec<(u8, u64)> = Vec::new();
    for &(rgb, w) in samples {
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

    #[inline]
    fn luma(rgb: [u8; 3]) -> u32 {
        (77 * rgb[0] as u32 + 150 * rgb[1] as u32 + 29 * rgb[2] as u32) >> 8
    }

    #[test]
    fn minority_line_mass_uses_dominant_cluster_median() {
        let mut samples = Vec::new();
        for _ in 0..90 {
            samples.push(([240, 200, 180], 1));
        }
        for _ in 0..10 {
            samples.push(([10, 10, 10], 1));
        }
        let rgb = summarize_cell(&samples);
        assert!(
            luma(rgb) > 80,
            "skin cluster median should win, got {rgb:?}"
        );
    }

    #[test]
    fn adjacent_bins_merge_for_median() {
        // Same skin tone split across quant bin boundary (>>3 step = 8).
        let mut samples = Vec::new();
        for _ in 0..50 {
            samples.push(([240, 200, 180], 1));
        }
        for _ in 0..50 {
            samples.push(([232, 192, 172], 1));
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
            samples.push(([240, 200, 180], 1));
        }
        samples.push(([10, 10, 10], 1));
        let rgb = summarize_cell(&samples);
        assert!(
            luma(rgb) > 80,
            "one line pixel must not pull median, got {rgb:?}"
        );
    }
}
