//! Contrast-aware outline expansion (PixelOE-style classical method, Rust-only).
//! Thickens thin high-contrast edges before bead-grid downsampling.

use ::image::RgbImage;

#[inline]
fn luma(rgb: [u8; 3]) -> u32 {
    (77 * rgb[0] as u32 + 150 * rgb[1] as u32 + 29 * rgb[2] as u32) >> 8
}

#[inline]
fn clamp_xy(x: i32, y: i32, w: i32, h: i32) -> (u32, u32) {
    (x.clamp(0, w - 1) as u32, y.clamp(0, h - 1) as u32)
}

/// Histogram median of luma values in a square window (radius `r`).
fn window_luma_stat(img: &RgbImage, cx: u32, cy: u32, r: i32, stat: Stat) -> u32 {
    let w = img.width() as i32;
    let h = img.height() as i32;
    let mut hist = [0u32; 256];
    let mut count = 0u32;
    for dy in -r..=r {
        for dx in -r..=r {
            let (x, y) = clamp_xy(cx as i32 + dx, cy as i32 + dy, w, h);
            let lu = luma(img.get_pixel(x, y).0) as usize;
            hist[lu] += 1;
            count += 1;
        }
    }
    if count == 0 {
        return 0;
    }
    match stat {
        Stat::Min => {
            for (lu, &c) in hist.iter().enumerate() {
                if c > 0 {
                    return lu as u32;
                }
            }
            0
        }
        Stat::Max => {
            for lu in (0..256).rev() {
                if hist[lu] > 0 {
                    return lu as u32;
                }
            }
            0
        }
        Stat::Median => {
            let target = count.div_ceil(2);
            let mut acc = 0u32;
            for (lu, &c) in hist.iter().enumerate() {
                acc += c;
                if acc >= target {
                    return lu as u32;
                }
            }
            hist.iter()
                .enumerate()
                .rfind(|(_, &c)| c > 0)
                .map(|(lu, _)| lu as u32)
                .unwrap_or(0)
        }
    }
}

#[derive(Copy, Clone)]
enum Stat {
    Min,
    Max,
    Median,
}

fn sigmoid_weight(x: i32) -> u8 {
    // Map polarity score to 0..255 (smooth step around zero).
    let t = (x as f32 / 6.0).tanh();
    ((t * 0.5 + 0.5) * 255.0).round().clamp(0.0, 255.0) as u8
}

/// Morphology: pick a neighbor RGB with min or max luma (3×3, including self).
fn morph_step(img: &RgbImage, dilate: bool) -> RgbImage {
    let w = img.width();
    let h = img.height();
    let mut out = RgbImage::new(w, h);
    for y in 0..h {
        for x in 0..w {
            let mut best = img.get_pixel(x, y).0;
            let mut best_l = luma(best);
            for dy in -1i32..=1 {
                for dx in -1i32..=1 {
                    let (nx, ny) = clamp_xy(x as i32 + dx, y as i32 + dy, w as i32, h as i32);
                    let p = img.get_pixel(nx, ny).0;
                    let lu = luma(p);
                    if dilate {
                        if lu > best_l {
                            best_l = lu;
                            best = p;
                        }
                    } else if lu < best_l {
                        best_l = lu;
                        best = p;
                    }
                }
            }
            out.put_pixel(x, y, ::image::Rgb(best));
        }
    }
    out
}

fn morph_iters(img: &RgbImage, dilate: bool, iters: u32) -> RgbImage {
    let mut cur = img.clone();
    for _ in 0..iters {
        cur = morph_step(&cur, dilate);
    }
    cur
}

/// Pick eroded or dilated result from polarity weight (no per-channel blend → fewer phantom colors).
fn pick_morph(eroded: [u8; 3], dilated: [u8; 3], w: u8) -> [u8; 3] {
    if w >= 128 {
        eroded
    } else {
        dilated
    }
}

/// Per-pixel outline expansion weight (0..255) and post-expansion detail priority (0..255).
pub struct OutlineMaps {
    pub expanded: RgbImage,
    pub detail_priority: Vec<u8>,
}

/// `cell_px` ≈ source pixels per bead cell (max of x/y scale).
pub fn contrast_aware_outline_expand(img: &RgbImage, cell_px: f32) -> OutlineMaps {
    let w = img.width();
    let h = img.height();
    let n = (w * h) as usize;
    let r_med = ((cell_px * 0.9).round() as i32).clamp(3, 14);
    let r_ext = ((cell_px * 0.55).round() as i32).clamp(2, 8);

    let mut polarity = vec![0i32; n];
    let mut contrast_raw = vec![0u8; n];
    let mut min_pol = i32::MAX;
    let mut max_pol = i32::MIN;

    for y in 0..h {
        for x in 0..w {
            let l_med = window_luma_stat(img, x, y, r_med, Stat::Median);
            let l_min = window_luma_stat(img, x, y, r_ext, Stat::Min);
            let l_max = window_luma_stat(img, x, y, r_ext, Stat::Max);
            let bright_dist = l_max.saturating_sub(l_med);
            let dark_dist = l_med.saturating_sub(l_min);
            let local_contrast = bright_dist + dark_dist;

            let pol = (l_med as i32 - 128) * 8 + (dark_dist as i32 - bright_dist as i32) * 3;
            min_pol = min_pol.min(pol);
            max_pol = max_pol.max(pol);

            let idx = (y * w + x) as usize;
            contrast_raw[idx] = local_contrast.min(255) as u8;
            polarity[idx] = pol;
        }
    }

    let mut blend_raw = vec![0u8; n];
    let mut min_w = u8::MAX;
    let mut max_w = 0u8;
    for (idx, &pol) in polarity.iter().enumerate() {
        let w = sigmoid_weight(pol);
        blend_raw[idx] = w;
        min_w = min_w.min(w);
        max_w = max_w.max(w);
    }
    if max_w > min_w {
        for v in blend_raw.iter_mut() {
            *v = ((*v as u32 - min_w as u32) * 255 / (max_w - min_w) as u32) as u8;
        }
    }

    const MORPH_ITERS: u32 = 1;
    let eroded = morph_iters(img, false, MORPH_ITERS);
    let dilated = morph_iters(img, true, MORPH_ITERS);

    const CONTRAST_FLOOR: u8 = 38;

    let mut expanded = RgbImage::new(w, h);
    let mut detail_priority = vec![0u8; n];
    for y in 0..h {
        for x in 0..w {
            let idx = (y * w + x) as usize;
            let orig = img.get_pixel(x, y).0;
            let contrast = contrast_raw[idx];
            let blended = if contrast < CONTRAST_FLOOR {
                orig
            } else {
                let bw = blend_raw[idx];
                let e = eroded.get_pixel(x, y).0;
                let d = dilated.get_pixel(x, y).0;
                pick_morph(e, d, bw)
            };
            expanded.put_pixel(x, y, ::image::Rgb(blended));

            if contrast < CONTRAST_FLOOR {
                detail_priority[idx] = 0;
                continue;
            }
            let chg = luma(orig).abs_diff(luma(blended));
            if chg < 5 && contrast < 40 {
                detail_priority[idx] = 0;
                continue;
            }
            let prio = ((blend_raw[idx] as u32 * contrast as u32) / 255)
                .saturating_add(chg)
                .min(255) as u8;
            detail_priority[idx] = if prio >= 70 { prio } else { 0 };
        }
    }

    OutlineMaps {
        expanded,
        detail_priority,
    }
}
