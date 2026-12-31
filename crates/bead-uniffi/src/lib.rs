//! `bead-uniffi` — UniFFI boundary for native mobile shells (SwiftUI, later Compose).
//!
//! Thin wrapper over `bead-core` with shared validation and DTOs. No UI or I/O.

mod contract;
mod generate;
mod palettes;

use bead_core::GeneratorKind as CoreGeneratorKind;
use contract::{
    clamp_border_rings, locked_grid_pair, presets_for_aspect, validate_grid_dimensions, GridSize,
    GRID_MAX, GRID_MIN, MAX_BORDER_RINGS,
};
use palettes::{entry_or_default, BUILTIN_PALETTES};

uniffi::setup_scaffolding!();

#[derive(uniffi::Enum)]
pub enum GeneratorKind {
    Staged,
    Gerstner,
}

impl From<GeneratorKind> for CoreGeneratorKind {
    fn from(value: GeneratorKind) -> Self {
        match value {
            GeneratorKind::Staged => CoreGeneratorKind::Staged,
            GeneratorKind::Gerstner => CoreGeneratorKind::Gerstner,
        }
    }
}

#[derive(uniffi::Record)]
pub struct GridSizeDto {
    pub width: u32,
    pub height: u32,
}

#[derive(uniffi::Record)]
pub struct PaletteInfo {
    pub id: String,
    pub brand: String,
    pub asset_stem: String,
}

#[derive(uniffi::Record)]
pub struct PaletteColorDto {
    pub code: String,
    pub name: String,
    /// `#RRGGBB` uppercase hex for UI swatches.
    pub rgb_hex: String,
}

#[derive(uniffi::Record)]
pub struct BeadPatternDto {
    pub width: u32,
    pub height: u32,
    pub cells: Vec<u16>,
    /// Parallel to `cells`: true where the bead cell is empty (no bead).
    pub cell_empty: Vec<bool>,
}

#[derive(uniffi::Record)]
pub struct ColorStatDto {
    pub code: String,
    pub name: String,
    pub count: u32,
}

#[derive(uniffi::Record)]
pub struct GenerateOutputDto {
    pub pattern: BeadPatternDto,
    pub stats: Vec<ColorStatDto>,
    pub summary: String,
    pub brand: String,
    pub preview_png: Vec<u8>,
    pub grid_png: Vec<u8>,
    pub pattern_json: String,
}

#[derive(uniffi::Record)]
pub struct GenerateSettingsDto {
    pub palette_id: String,
    pub generator: GeneratorKind,
    pub limit_colors: bool,
    pub max_colors: u32,
    pub despeckle_on: bool,
    pub despeckle: u32,
    pub width: u32,
    pub border_rings: u32,
}

#[derive(uniffi::Error, Debug, thiserror::Error)]
pub enum BeadsmithError {
    #[error("validation: {message}")]
    Validation { message: String },
    #[error("generation: {message}")]
    Generation { message: String },
}

fn grid_to_dto(g: GridSize) -> GridSizeDto {
    GridSizeDto {
        width: g.width,
        height: g.height,
    }
}

#[uniffi::export]
pub fn contract_grid_min() -> u32 {
    GRID_MIN
}

#[uniffi::export]
pub fn contract_grid_max() -> u32 {
    GRID_MAX
}

#[uniffi::export]
pub fn contract_max_border_rings() -> u32 {
    MAX_BORDER_RINGS
}

#[uniffi::export]
pub fn default_generate_settings() -> GenerateSettingsDto {
    GenerateSettingsDto {
        palette_id: contract::DEFAULT_PALETTE_ID.to_string(),
        generator: GeneratorKind::Staged,
        limit_colors: false,
        max_colors: 24,
        despeckle_on: false,
        despeckle: 2,
        width: 100,
        border_rings: 0,
    }
}

#[uniffi::export]
pub fn normalize_settings(mut settings: GenerateSettingsDto) -> GenerateSettingsDto {
    if entry_or_default(&settings.palette_id).id != settings.palette_id {
        settings.palette_id = contract::DEFAULT_PALETTE_ID.to_string();
    }
    settings.border_rings = clamp_border_rings(settings.border_rings);
    settings.width = settings.width.clamp(GRID_MIN, GRID_MAX);
    settings
}

#[uniffi::export]
pub fn compute_locked_grid_pair(value: u32, aspect: f64, value_is_width: bool) -> GridSizeDto {
    grid_to_dto(locked_grid_pair(value, aspect, value_is_width))
}

#[uniffi::export]
pub fn compute_presets_for_aspect(aspect: f64) -> Vec<GridSizeDto> {
    presets_for_aspect(aspect)
        .into_iter()
        .map(grid_to_dto)
        .collect()
}

#[uniffi::export]
pub fn list_builtin_palettes() -> Vec<PaletteInfo> {
    BUILTIN_PALETTES
        .iter()
        .map(|e| PaletteInfo {
            id: e.id.to_string(),
            brand: e.brand.to_string(),
            asset_stem: e.asset_stem.to_string(),
        })
        .collect()
}

#[uniffi::export]
pub fn resolve_palette_id(palette_id: String) -> PaletteInfo {
    let e = entry_or_default(&palette_id);
    PaletteInfo {
        id: e.id.to_string(),
        brand: e.brand.to_string(),
        asset_stem: e.asset_stem.to_string(),
    }
}

/// Parse palette JSON for grid rendering (engine order). Fails if JSON is invalid.
#[uniffi::export]
pub fn parse_palette_colors(palette_json: String) -> Result<Vec<PaletteColorDto>, BeadsmithError> {
    let value: serde_json::Value =
        serde_json::from_str(&palette_json).map_err(|e| BeadsmithError::Validation {
            message: format!("palette JSON parse failed: {e}"),
        })?;
    let colors = value
        .get("colors")
        .and_then(|c| c.as_array())
        .ok_or_else(|| BeadsmithError::Validation {
            message: "palette JSON missing colors array".to_string(),
        })?;
    let mut out = Vec::with_capacity(colors.len());
    for c in colors {
        let code =
            c.get("code")
                .and_then(|v| v.as_str())
                .ok_or_else(|| BeadsmithError::Validation {
                    message: "palette color missing code".to_string(),
                })?;
        let name = c.get("name").and_then(|v| v.as_str()).unwrap_or(code);
        let rgb =
            c.get("rgb")
                .and_then(|v| v.as_str())
                .ok_or_else(|| BeadsmithError::Validation {
                    message: format!("palette color {code} missing rgb"),
                })?;
        out.push(PaletteColorDto {
            code: code.to_string(),
            name: name.to_string(),
            rgb_hex: normalize_hex(rgb),
        });
    }
    Ok(out)
}

fn normalize_hex(hex: &str) -> String {
    let mut s = hex.trim().trim_start_matches('#').to_uppercase();
    if s.len() == 3 {
        s = s.chars().flat_map(|c| [c, c]).collect();
    }
    format!("#{s}")
}

#[uniffi::export]
pub fn generate_pattern(
    image_bytes: Vec<u8>,
    palette_json: String,
    width: u32,
    height: u32,
    max_colors: Option<u32>,
    despeckle: Option<u32>,
    generator: GeneratorKind,
) -> Result<GenerateOutputDto, BeadsmithError> {
    validate_grid_dimensions(width, height)
        .map_err(|message| BeadsmithError::Validation { message })?;
    if let Some(0) = max_colors {
        return Err(BeadsmithError::Validation {
            message: "max_colors must be >= 1 when enabled".to_string(),
        });
    }
    generate::generate_inner(
        &image_bytes,
        &palette_json,
        width,
        height,
        max_colors,
        despeckle,
        generator.into(),
    )
    .map_err(|e| BeadsmithError::Generation {
        message: e.to_string(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use generate::generate_inner;

    const VALID_PALETTE: &str = r##"{
        "brand": "Test",
        "colors": [
            { "code": "R", "name": "Red",   "rgb": "#FF0000" },
            { "code": "B", "name": "Blue",  "rgb": "#0000FF" }
        ]
    }"##;

    fn valid_png(w: u32, h: u32) -> Vec<u8> {
        let img = ::image::RgbImage::from_fn(w, h, |x, y| {
            ::image::Rgb([(x % 256) as u8, (y % 256) as u8, ((x + y) % 256) as u8])
        });
        let mut buf = std::io::Cursor::new(Vec::new());
        ::image::DynamicImage::ImageRgb8(img)
            .write_to(&mut buf, ::image::ImageFormat::Png)
            .expect("png");
        buf.into_inner()
    }

    #[test]
    fn export_matches_inner() {
        let png = valid_png(32, 40);
        let out = generate_pattern(
            png.clone(),
            VALID_PALETTE.to_string(),
            16,
            20,
            None,
            None,
            GeneratorKind::Staged,
        )
        .expect("ok");
        assert_eq!(out.pattern.width, 16);
        let inner = generate_inner(
            &png,
            VALID_PALETTE,
            16,
            20,
            None,
            None,
            CoreGeneratorKind::Staged,
        )
        .expect("inner");
        assert_eq!(out.pattern.cells, inner.pattern.cells);
        assert_eq!(out.pattern.cell_empty, inner.pattern.cell_empty);
    }

    #[test]
    fn palette_list_non_empty() {
        assert_eq!(list_builtin_palettes().len(), 14);
    }
}
