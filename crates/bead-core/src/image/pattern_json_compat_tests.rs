//! pattern.json backward compatibility: integer-only cells arrays.

use crate::models::BeadPattern;
use crate::pipeline::{pattern_json, GenerateResult};
use crate::statistics::{count_colors, total_beads};
use crate::{generate_pattern, load_palette, GenerateOptions};

#[test]
fn opaque_pattern_json_cells_stay_integer_array() {
    const PALETTE: &str = r##"{"brand":"T","colors":[{"code":"A","name":"A","rgb":"#FF0000"},{"code":"B","name":"B","rgb":"#0000FF"}]}"##;
    let palette = load_palette(PALETTE.as_bytes()).unwrap();
    let img = ::image::RgbImage::from_pixel(4, 4, ::image::Rgb([200, 10, 10]));
    let mut png = Vec::new();
    ::image::DynamicImage::ImageRgb8(img)
        .write_to(
            &mut std::io::Cursor::new(&mut png),
            ::image::ImageFormat::Png,
        )
        .unwrap();
    let opts = GenerateOptions {
        width: 2,
        height: 2,
        ..Default::default()
    };
    let result = generate_pattern(&png, &palette, &opts).unwrap();
    let json = pattern_json(&result);
    let v: serde_json::Value = serde_json::from_str(&json).unwrap();
    let cells = v["cells"].as_array().unwrap();
    assert!(cells.iter().all(|c| c.is_u64()));
    assert_eq!(
        v["total"].as_u64().unwrap(),
        total_beads(&result.pattern) as u64
    );
    let stat_sum: u64 = count_colors(&result.pattern, &palette)
        .iter()
        .map(|s| s.count as u64)
        .sum();
    assert_eq!(v["total"].as_u64().unwrap(), stat_sum);
}

#[test]
fn mixed_null_cells_serialize_and_total_counts_filled_only() {
    let pattern = BeadPattern {
        width: 2,
        height: 2,
        cells: vec![Some(0), None, None, Some(1)],
    };
    let stats = crate::statistics::count_colors(
        &pattern,
        &load_palette(
            br##"{"brand":"T","colors":[{"code":"A","name":"A","rgb":"#000000"},{"code":"B","name":"B","rgb":"#FFFFFF"}]}"##,
        )
        .unwrap(),
    );
    let result = GenerateResult {
        pattern,
        stats: stats.clone(),
        summary: String::new(),
        brand: "T".to_string(),
        preview_png: vec![],
        grid_png: vec![],
    };
    let json = pattern_json(&result);
    let v: serde_json::Value = serde_json::from_str(&json).unwrap();
    assert_eq!(v["total"].as_u64(), Some(2));
    let cells = v["cells"].as_array().unwrap();
    assert_eq!(cells.len(), 4);
    assert!(cells[0].is_u64());
    assert!(cells[1].is_null());
}
