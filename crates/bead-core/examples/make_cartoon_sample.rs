//! One-off: write a flat cartoon test PNG to stdout path (for local demos).
use ::image::{ImageBuffer, Rgb, RgbImage};

fn main() {
    let w = 160u32;
    let h = 200u32;
    let mut img: RgbImage = ImageBuffer::from_fn(w, h, |_, _| Rgb([240, 200, 180]));
    for x in 40..120 {
        img.put_pixel(x, 30, Rgb([10, 10, 10]));
        img.put_pixel(x, 170, Rgb([10, 10, 10]));
    }
    for y in 30..171 {
        img.put_pixel(40, y, Rgb([10, 10, 10]));
        img.put_pixel(119, y, Rgb([10, 10, 10]));
    }
    for (x, y) in [(55u32, 70u32), (85, 70)] {
        img.put_pixel(x, y, Rgb([255, 255, 255]));
        img.put_pixel(x + 1, y, Rgb([250, 250, 255]));
    }
    let path = std::env::args()
        .nth(1)
        .unwrap_or_else(|| "/opt/cursor/artifacts/cartoon-comparison/cartoon-test-src.png".into());
    img.save(&path).expect("save png");
    eprintln!("wrote {path}");
}
