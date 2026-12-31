//! Generation bridge — `pipeline::generate_pattern` only (AGENTS.md rule 4).

use bead_core::pipeline::pattern_json;
use bead_core::{generate_pattern, load_palette, GenerateOptions, GenerateResult, GeneratorKind};

use crate::{BeadPatternDto, ColorStatDto, GenerateOutputDto};

pub fn generate_inner(
    image_bytes: &[u8],
    palette_json: &str,
    width: u32,
    height: u32,
    max_colors: Option<u32>,
    despeckle: Option<u32>,
    generator: GeneratorKind,
) -> Result<GenerateOutputDto, bead_core::BeadError> {
    let palette = load_palette(palette_json.as_bytes())?;
    let opts = GenerateOptions {
        width,
        height,
        max_colors,
        despeckle,
        generator,
        ..Default::default()
    };
    let result = generate_pattern(image_bytes, &palette, &opts)?;
    let pj = pattern_json(&result);
    Ok(map_result(result, pj))
}

fn map_result(result: GenerateResult, pattern_json: String) -> GenerateOutputDto {
    let bead_core::GenerateResult {
        pattern,
        stats,
        summary,
        brand,
        preview_png,
        grid_png,
    } = result;

    GenerateOutputDto {
        pattern: BeadPatternDto {
            width: pattern.width,
            height: pattern.height,
            cells: pattern
                .cells
                .iter()
                .map(|c| c.unwrap_or(0))
                .collect(),
            cell_empty: pattern.cells.iter().map(|c| c.is_none()).collect(),
        },
        stats: stats
            .into_iter()
            .map(|c| ColorStatDto {
                code: c.code,
                name: c.name,
                count: c.count,
            })
            .collect(),
        summary,
        brand,
        preview_png,
        grid_png,
        pattern_json,
    }
}
