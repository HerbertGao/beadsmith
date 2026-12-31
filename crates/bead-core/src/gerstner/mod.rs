//! Gerstner superpixel generation — an opt-in, deterministic SLIC-variant front
//! end that jointly downsamples + assigns a cropped source image into a `w×h`
//! bead grid, then snaps each cell's Oklab cluster centroid to the fixed palette
//! (see the `gerstner-superpixel` spec, the authoritative determinism contract).
//!
//! Determinism is a hard gate. Every rule below is byte-for-byte reproducible on
//! the same machine (f32 → same-machine canonical, like `OklabMatcher`): real
//! per-axis step, explicit round-0 centroids, original-grid-anchored candidate
//! sets, snapshot-style assign-then-update, fixed row-major f32 accumulation
//! order, fixed tie-break (smallest seed index), and exactly `T` rounds. No
//! randomness, no `rayon`, no `HashMap`/`HashSet` iteration-order leak, no
//! `mul_add`/FMA.

use crate::image::{cell_is_transparent, rgb_for_alpha_match};
use crate::matcher::{check_palette_len, srgb_to_oklab};
use crate::models::{BeadPattern, PixelGrid};
use crate::palette::Palette;
use crate::BeadError;
use ::image::RgbaImage;

/// Which generation front end `generate_pattern` uses (the branch itself lives
/// in `pipeline`). `Staged` is the default staged path (`image_to_grid` →
/// matcher); `Gerstner` is the opt-in superpixel path (this module).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum GeneratorKind {
    /// Default staged path (crop → resize → per-pixel palette match).
    #[default]
    Staged,
    /// Opt-in Gerstner superpixel path (deterministic SLIC + Oklab snap).
    Gerstner,
    /// Cartoon flat-art path: per-cell dominant color + line/highlight preservation.
    Cartoon,
}

/// Compactness weight `m` on the spatial term (fixed compile-time constant,
/// visually tuned — not a runtime input, not in the CLI). Squared into the
/// distance as `m²·((Δx/S_x)² + (Δy/S_y)²)`.
const M: f32 = 0.1;

/// Fixed iteration count `T` (compile-time constant). Exactly `T` assign+update
/// rounds run — no residual/threshold early stop (a determinism requirement).
const T: usize = 10;

/// Gerstner front end: assign the already-cropped source `img` (`W×H`) into a
/// `width×height` bead grid via a deterministic SLIC variant, then snap each
/// cell's Oklab cluster centroid to the fixed `palette`, producing a full-board
/// `BeadPattern` (`cells.len() == width*height`, every cell a legal palette
/// index — never invents an intermediate color).
///
/// Cropping to the target aspect ratio is the pipeline's job (`crop_center`);
/// this takes the cropped source. Returns `Err(BeadError::InvalidImage)` on the
/// upsampling guard (`W < width || H < height`, i.e. `S < 1`), and
/// `Err(BeadError::InvalidPalette)` on an empty/oversized palette (same guard as
/// the matchers). Never panics.
/// Build a foreground-weighted downsample grid (one cell per bead) from RGBA.
fn rgba_to_weighted_grid(img: &RgbaImage, width: u32, height: u32) -> PixelGrid {
    let big_w = img.width() as usize;
    let big_h = img.height() as usize;
    let w = width as usize;
    let h = height as usize;
    let mut pixels = vec![[0u8; 3]; w * h];
    let mut alphas = vec![0u8; w * h];
    let sx = img.width() as f32 / width as f32;
    let sy = img.height() as f32 / height as f32;

    for j in 0..h {
        for i in 0..w {
            let x0 = (i as f32 * sx) as u32;
            let y0 = (j as f32 * sy) as u32;
            let x1 = (((i + 1) as f32) * sx).ceil() as u32;
            let y1 = (((j + 1) as f32) * sy).ceil() as u32;
            let x1 = x1.min(img.width());
            let y1 = y1.min(img.height());
            let mut sum_r = 0f32;
            let mut sum_g = 0f32;
            let mut sum_b = 0f32;
            let mut sum_a = 0f32;
            let mut sum_alpha_bytes = 0u32;
            let mut count = 0u32;
            for y in y0..y1 {
                for x in x0..x1 {
                    let p = img.get_pixel(x, y).0;
                    let a = p[3] as f32 / 255.0;
                    count += 1;
                    sum_alpha_bytes += p[3] as u32;
                    let [r, g, b] = rgb_for_alpha_match(p[0], p[1], p[2], p[3]);
                    sum_r += r as f32 * a;
                    sum_g += g as f32 * a;
                    sum_b += b as f32 * a;
                    sum_a += a;
                }
            }
            let idx = j * w + i;
            if sum_a <= 0.0 {
                pixels[idx] = [0, 0, 0];
                alphas[idx] = 0;
            } else {
                let inv = 1.0 / sum_a;
                pixels[idx] = [
                    (sum_r * inv).round().clamp(0.0, 255.0) as u8,
                    (sum_g * inv).round().clamp(0.0, 255.0) as u8,
                    (sum_b * inv).round().clamp(0.0, 255.0) as u8,
                ];
                alphas[idx] = (sum_alpha_bytes as f32 / count.max(1) as f32).min(255.0) as u8;
            }
        }
    }
    let _ = (big_w, big_h);
    PixelGrid {
        width,
        height,
        pixels,
        alphas,
    }
}

pub(crate) fn superpixel_assign(
    img: &::image::RgbImage,
    palette: &Palette,
    width: u32,
    height: u32,
) -> Result<BeadPattern, BeadError> {
    let big_w = img.width();
    let big_h = img.height();
    let px_lab: Vec<[f32; 3]> = img.pixels().map(|p| srgb_to_oklab(p.0)).collect();
    let pixel_weight: Vec<f32> = vec![1.0; px_lab.len()];
    superpixel_slic(
        big_w,
        big_h,
        palette,
        width,
        height,
        &px_lab,
        &pixel_weight,
        None,
    )
}

fn cell_source_bounds(
    i: usize,
    j: usize,
    s_x: f32,
    s_y: f32,
    big_w: u32,
    big_h: u32,
) -> (u32, u32, u32, u32) {
    let x0 = (i as f32 * s_x) as u32;
    let y0 = (j as f32 * s_y) as u32;
    let x1 = (((i + 1) as f32) * s_x).ceil() as u32;
    let y1 = (((j + 1) as f32) * s_y).ceil() as u32;
    (x0, y0, x1.min(big_w), y1.min(big_h))
}

fn max_alpha_pixel_in_cell(
    px_alpha: &[u8],
    big_w_us: usize,
    x0: u32,
    y0: u32,
    x1: u32,
    y1: u32,
) -> (usize, usize) {
    let mut best = (x0 as usize, y0 as usize);
    let mut best_a = px_alpha[best.1 * big_w_us + best.0];
    for y in y0..y1 {
        for x in x0..x1 {
            let a = px_alpha[y as usize * big_w_us + x as usize];
            if a > best_a {
                best_a = a;
                best = (x as usize, y as usize);
            }
        }
    }
    best
}

#[allow(clippy::too_many_arguments)]
fn superpixel_slic(
    big_w: u32,
    big_h: u32,
    palette: &Palette,
    width: u32,
    height: u32,
    px_lab: &[[f32; 3]],
    pixel_weight: &[f32],
    px_alpha: Option<&[u8]>,
) -> Result<BeadPattern, BeadError> {
    if width == 0 || height == 0 {
        return Err(BeadError::InvalidImage {
            reason: "Gerstner target width or height is 0".to_string(),
        });
    }
    if big_w < width || big_h < height {
        return Err(BeadError::InvalidImage {
            reason: format!(
                "Gerstner requires target <= source (S >= 1): target {width}x{height} exceeds cropped source {big_w}x{big_h}"
            ),
        });
    }
    check_palette_len(palette)?;

    let w = width as usize;
    let h = height as usize;
    let big_w_us = big_w as usize;
    let big_h_us = big_h as usize;
    let seed_count = w * h;
    debug_assert_eq!(px_lab.len(), big_w_us * big_h_us);
    debug_assert_eq!(pixel_weight.len(), big_w_us * big_h_us);

    let s_x = big_w as f32 / width as f32;
    let s_y = big_h as f32 / height as f32;

    let mut centroid_lab: Vec<[f32; 3]> = vec![[0.0; 3]; seed_count];
    let mut centroid_pos: Vec<[f32; 2]> = vec![[0.0; 2]; seed_count];

    for j in 0..h {
        for i in 0..w {
            let k = j * w + i;
            let cx = (i as f32 + 0.5) * s_x;
            let cy = (j as f32 + 0.5) * s_y;
            let mut px = (cx.round() as i64).clamp(0, big_w as i64 - 1) as usize;
            let mut py = (cy.round() as i64).clamp(0, big_h as i64 - 1) as usize;
            if let Some(alphas) = px_alpha {
                if alphas[py * big_w_us + px] == 0 {
                    let (x0, y0, x1, y1) = cell_source_bounds(i, j, s_x, s_y, big_w, big_h);
                    let (bx, by) = max_alpha_pixel_in_cell(alphas, big_w_us, x0, y0, x1, y1);
                    if alphas[by * big_w_us + bx] > 0 {
                        px = bx;
                        py = by;
                    }
                }
            }
            centroid_lab[k] = px_lab[py * big_w_us + px];
            centroid_pos[k] = [px as f32, py as f32];
        }
    }

    let mut assign: Vec<usize> = vec![0; big_w_us * big_h_us];

    for _round in 0..T {
        for y in 0..big_h_us {
            for x in 0..big_w_us {
                let pidx = y * big_w_us + x;
                let lab = px_lab[pidx];

                let gi = ((x as f32 / s_x).floor() as i64).clamp(0, w as i64 - 1);
                let gj = ((y as f32 / s_y).floor() as i64).clamp(0, h as i64 - 1);

                let mut best_d = f32::INFINITY;
                let mut best_k = gj as usize * w + gi as usize;
                for dj in -1i64..=1 {
                    let nj = gj + dj;
                    if nj < 0 || nj >= h as i64 {
                        continue;
                    }
                    for di in -1i64..=1 {
                        let ni = gi + di;
                        if ni < 0 || ni >= w as i64 {
                            continue;
                        }
                        let nk = nj as usize * w + ni as usize;
                        let c = centroid_lab[nk];
                        let dl = lab[0] - c[0];
                        let da = lab[1] - c[1];
                        let db = lab[2] - c[2];
                        let dpx = (x as f32 - centroid_pos[nk][0]) / s_x;
                        let dpy = (y as f32 - centroid_pos[nk][1]) / s_y;
                        let d = dl * dl + da * da + db * db + M * M * (dpx * dpx + dpy * dpy);
                        if d < best_d {
                            best_d = d;
                            best_k = nk;
                        }
                    }
                }
                assign[pidx] = best_k;
            }
        }

        let mut sum_lab: Vec<[f32; 3]> = vec![[0.0; 3]; seed_count];
        let mut sum_pos: Vec<[f32; 2]> = vec![[0.0; 2]; seed_count];
        let mut weight_sum: Vec<f32> = vec![0.0; seed_count];
        for y in 0..big_h_us {
            for x in 0..big_w_us {
                let pidx = y * big_w_us + x;
                let wt = pixel_weight[pidx];
                if wt <= 0.0 {
                    continue;
                }
                let k = assign[pidx];
                let lab = px_lab[pidx];
                sum_lab[k][0] += lab[0] * wt;
                sum_lab[k][1] += lab[1] * wt;
                sum_lab[k][2] += lab[2] * wt;
                sum_pos[k][0] += x as f32 * wt;
                sum_pos[k][1] += y as f32 * wt;
                weight_sum[k] += wt;
            }
        }
        for k in 0..seed_count {
            let wf = weight_sum[k];
            if wf > 0.0 {
                centroid_lab[k] = [sum_lab[k][0] / wf, sum_lab[k][1] / wf, sum_lab[k][2] / wf];
                centroid_pos[k] = [sum_pos[k][0] / wf, sum_pos[k][1] / wf];
            }
        }
    }

    let pal_lab: Vec<[f32; 3]> = palette
        .colors
        .iter()
        .map(|c| srgb_to_oklab(c.rgb))
        .collect();

    let cells: Vec<Option<u16>> = (0..seed_count)
        .map(|k| Some(oklab_argmin(centroid_lab[k], &pal_lab)))
        .collect();

    Ok(BeadPattern {
        width,
        height,
        cells,
    })
}

/// Gerstner on RGBA: alpha-weighted SLIC; fully transparent source pixels skip clustering.
pub(crate) fn superpixel_assign_rgba(
    img: &RgbaImage,
    palette: &Palette,
    width: u32,
    height: u32,
) -> Result<BeadPattern, BeadError> {
    let big_w = img.width();
    let big_h = img.height();
    let n = (big_w * big_h) as usize;
    let mut px_lab = Vec::with_capacity(n);
    let mut pixel_weight = Vec::with_capacity(n);
    let mut px_alpha = Vec::with_capacity(n);
    for p in img.pixels() {
        let [r, g, b, a] = p.0;
        px_alpha.push(a);
        pixel_weight.push(a as f32 / 255.0);
        let [r, g, b] = rgb_for_alpha_match(r, g, b, a);
        px_lab.push(srgb_to_oklab([r, g, b]));
    }
    let mut pattern = superpixel_slic(
        big_w,
        big_h,
        palette,
        width,
        height,
        &px_lab,
        &pixel_weight,
        Some(&px_alpha),
    )?;
    let grid = rgba_to_weighted_grid(img, width, height);
    let pal_lab: Vec<[f32; 3]> = palette
        .colors
        .iter()
        .map(|c| srgb_to_oklab(c.rgb))
        .collect();
    pattern.cells = pattern
        .cells
        .into_iter()
        .enumerate()
        .map(|(i, c)| {
            if cell_is_transparent(&grid, i) {
                None
            } else if grid.alpha_at(i) < 255 {
                Some(oklab_argmin(srgb_to_oklab(grid.pixels[i]), &pal_lab))
            } else {
                c
            }
        })
        .collect();
    Ok(pattern)
}

/// Nearest palette color to an Oklab coordinate: ΔEok² (`(ΔL)²+(Δa)²+(Δb)²`, not
/// sqrt-ed), strict `<` so the lowest index wins on a tie — same rule as
/// `OklabMatcher`, but keyed on an Oklab coordinate rather than RGB. `pal_lab` is
/// non-empty (guarded by `check_palette_len`) and ≤ 65536 long, so `best` is
/// always set and fits in `u16`.
fn oklab_argmin(target: [f32; 3], pal_lab: &[[f32; 3]]) -> u16 {
    let mut best_i: usize = 0;
    let mut best_d: f32 = f32::INFINITY;
    for (i, c) in pal_lab.iter().enumerate() {
        let dl = target[0] - c[0];
        let da = target[1] - c[1];
        let db = target[2] - c[2];
        let d = dl * dl + da * da + db * db;
        if d < best_d {
            best_d = d;
            best_i = i;
        }
    }
    best_i as u16
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::palette::PaletteColor;
    use ::image::{Rgb, RgbImage};

    fn palette_from(colors: &[(&str, [u8; 3])]) -> Palette {
        Palette {
            brand: "Test".to_string(),
            colors: colors
                .iter()
                .map(|(code, rgb)| PaletteColor {
                    code: code.to_string(),
                    name: code.to_string(),
                    rgb: *rgb,
                })
                .collect(),
        }
    }

    /// A small synthetic RGB image: left half red, right half blue (hand-built,
    /// no binary fixture).
    fn two_color_img(w: u32, h: u32) -> RgbImage {
        RgbImage::from_fn(w, h, |x, _| {
            if x < w / 2 {
                Rgb([200, 20, 20])
            } else {
                Rgb([20, 20, 200])
            }
        })
    }

    /// A diagonal gradient image (distinct per-pixel colors → forces seed drift
    /// across rounds).
    fn gradient_img(w: u32, h: u32) -> RgbImage {
        RgbImage::from_fn(w, h, |x, y| {
            Rgb([(x % 256) as u8, (y % 256) as u8, ((x + y) % 256) as u8])
        })
    }

    fn rgb_bw_palette() -> Palette {
        palette_from(&[
            ("R", [255, 0, 0]),
            ("G", [0, 255, 0]),
            ("B", [0, 0, 255]),
            ("K", [0, 0, 0]),
            ("W", [255, 255, 255]),
        ])
    }

    #[test]
    fn rgba_to_weighted_grid_weighted_mean_not_saturated_white() {
        use ::image::{Rgba, RgbaImage};
        let cream = [245u8, 235, 210];
        let mut img = RgbaImage::new(4, 4);
        for p in img.pixels_mut() {
            *p = Rgba([cream[0], cream[1], cream[2], 200]);
        }
        let grid = rgba_to_weighted_grid(&img, 1, 1);
        assert_ne!(
            grid.pixels[0],
            [255, 255, 255],
            "weighted mean must not clip to white"
        );
        assert_eq!(
            grid.pixels[0], cream,
            "cream input should average to itself"
        );
    }

    #[test]
    fn gerstner_rgba_edge_cell_uses_grid_not_cyan_fringe() {
        use ::image::{Rgba, RgbaImage};
        const CREAM: [u8; 3] = [245, 235, 210];
        const CYAN: [u8; 3] = [0, 200, 200];
        let mut img = RgbaImage::new(8, 8);
        for p in img.pixels_mut() {
            *p = Rgba([0, 0, 0, 0]);
        }
        for y in 0..8 {
            for x in 0..6 {
                img.put_pixel(x, y, Rgba([CREAM[0], CREAM[1], CREAM[2], 255]));
            }
        }
        // Low-alpha cyan fringe along the subject edge (Vision-style halo).
        for y in 0..4 {
            img.put_pixel(7, y, Rgba([CYAN[0], CYAN[1], CYAN[2], 28]));
        }
        let palette = palette_from(&[("CR", CREAM), ("CY", CYAN)]);
        let pat = superpixel_assign_rgba(&img, &palette, 2, 2).expect("rgba gerstner");
        assert_eq!(
            pat.cells[1],
            Some(0),
            "edge cell with cream + cyan fringe should match cream, got {:?}",
            pat.cells
        );
    }

    #[test]
    fn gerstner_rgba_semi_transparent_edge_not_whitewashed() {
        use ::image::{Rgba, RgbaImage};
        let mut img = RgbaImage::new(8, 8);
        for p in img.pixels_mut() {
            *p = Rgba([0, 0, 0, 0]);
        }
        for y in 0..8 {
            for x in 0..4 {
                img.put_pixel(x, y, Rgba([255, 0, 0, 160]));
            }
            // Anti-aliased edge bead column (still filled, must not snap to white).
            img.put_pixel(4, y, Rgba([255, 0, 0, 160]));
        }
        let palette = palette_from(&[("R", [255, 0, 0]), ("W", [255, 255, 255])]);
        let pat = superpixel_assign_rgba(&img, &palette, 2, 2).expect("rgba gerstner");
        let left = [pat.cells[0], pat.cells[2]];
        assert!(
            left.iter().all(|c| *c == Some(0)),
            "semi-transparent foreground on transparent bg must stay red, got {:?}",
            pat.cells
        );
    }

    // 6.1 — same shape: width/height carried over, cells.len() == w*h, every cell
    // a legal palette index.
    #[test]
    fn gerstner_same_shape_and_legal_indices() {
        let img = two_color_img(16, 16);
        let palette = rgb_bw_palette();
        let (w, h) = (4u32, 4u32);
        let pat = superpixel_assign(&img, &palette, w, h).expect("must generate");
        assert_eq!(pat.width, w);
        assert_eq!(pat.height, h);
        assert_eq!(pat.cells.len() as u32, w * h);
        assert!(pat.cells.iter().all(|c| {
            c.map(|i| (i as usize) < palette.colors.len())
                .unwrap_or(true)
        }));
    }

    // 6.2 — same-machine repeated generation is byte-for-byte equal.
    #[test]
    fn gerstner_repeat_byte_identical() {
        let img = gradient_img(20, 24);
        let palette = rgb_bw_palette();
        let (w, h) = (5u32, 6u32);
        let a = superpixel_assign(&img, &palette, w, h).expect("first");
        let b = superpixel_assign(&img, &palette, w, h).expect("second");
        assert_eq!(
            a, b,
            "same-machine repeated Gerstner must be byte-identical"
        );
    }

    // 6.3 — every output color is inside the palette (no off-board color).
    #[test]
    fn gerstner_colors_in_palette() {
        let img = gradient_img(24, 24);
        let palette = rgb_bw_palette();
        let pat = superpixel_assign(&img, &palette, 6, 6).expect("must generate");
        assert!(pat.cells.iter().all(|c| {
            c.map(|i| (i as usize) < palette.colors.len())
                .unwrap_or(true)
        }));
    }

    // 6.6 — upsampling guard: target > source (S < 1) → Err(InvalidImage) whose
    // reason names the Gerstner constraint; never panics.
    #[test]
    fn gerstner_upsampling_rejected() {
        let img = two_color_img(4, 4);
        let palette = rgb_bw_palette();
        // target 8x8 > source 4x4 → S < 1.
        let err = superpixel_assign(&img, &palette, 8, 8).expect_err("upsampling must reject");
        match err {
            BeadError::InvalidImage { reason } => {
                assert!(
                    reason.contains("Gerstner") && reason.contains("target"),
                    "reason must name the Gerstner target/source constraint, got: {reason:?}"
                );
            }
            other => panic!("expected InvalidImage, got {other:?}"),
        }
        // one-axis upsampling also rejects (H < h).
        assert!(matches!(
            superpixel_assign(&img, &palette, 4, 8),
            Err(BeadError::InvalidImage { .. })
        ));
    }

    // 6.7 — every source pixel is assigned even after seeds drift (T>1 on a
    // gradient): output has no undefined cell (all legal indices), and it is
    // reproducible (fixed tie-break → smallest seed index).
    #[test]
    fn gerstner_every_pixel_assigned_after_drift() {
        // A wide-range horizontal red->blue ramp: per-column variation forces
        // seeds to drift across the T rounds, and (unlike a near-black gradient)
        // the R/G/B/K/W palette can actually distinguish the ends — so a collapsed
        // or gap-leaving assignment shows up as a single distinct cell below.
        let img = RgbImage::from_fn(30, 18, |x, _| {
            let t = (x * 255 / 29) as u8;
            Rgb([255 - t, 0, t])
        });
        let palette = rgb_bw_palette();
        let (w, h) = (5u32, 3u32);
        let pat = superpixel_assign(&img, &palette, w, h).expect("must generate");
        assert_eq!(pat.cells.len() as u32, w * h);
        assert!(
            pat.cells.iter().all(|c| {
                c.map(|i| (i as usize) < palette.colors.len())
                    .unwrap_or(true)
            }),
            "no undefined/out-of-board cell after seed drift"
        );
        // Assignment-sensitive: the ramp must resolve to more than one palette
        // color; a broken assignment (all pixels folding into one cluster) would
        // collapse this to a single distinct cell.
        assert!(
            pat.cells.iter().any(|c| c != &pat.cells[0]),
            "ramp input must yield more than one distinct cell (assignment varies, not collapsed)"
        );
        // reproducible (deterministic tie-break).
        let again = superpixel_assign(&img, &palette, w, h).expect("again");
        assert_eq!(pat, again);
    }

    // Palette guard: empty palette rejected with InvalidPalette (shared
    // check_palette_len), before any assignment.
    #[test]
    fn gerstner_empty_palette_rejected() {
        let img = two_color_img(8, 8);
        let empty = Palette {
            brand: "Empty".to_string(),
            colors: vec![],
        };
        match superpixel_assign(&img, &empty, 4, 4) {
            Err(BeadError::InvalidPalette { reason }) => {
                assert!(reason.contains("no colors"), "got: {reason:?}")
            }
            other => panic!("expected InvalidPalette, got {other:?}"),
        }
    }

    // The two-color fixture snaps left cells to red and right cells to blue — the
    // clusters resolve to the perceptually nearest palette bead, proving the
    // Oklab snap is spatially coherent (not scrambled).
    #[test]
    fn gerstner_two_color_snaps_left_red_right_blue() {
        let img = two_color_img(16, 8);
        let palette = rgb_bw_palette(); // R=0, B=2
        let (w, h) = (4u32, 2u32);
        let pat = superpixel_assign(&img, &palette, w, h).expect("must generate");
        // left column of cells -> red (index 0), right column -> blue (index 2).
        for j in 0..h as usize {
            let left = pat.cells[j * w as usize];
            let right = pat.cells[j * w as usize + (w as usize - 1)];
            assert_eq!(left, Some(0), "leftmost cell should snap to red");
            assert_eq!(right, Some(2), "rightmost cell should snap to blue");
        }
    }
}
