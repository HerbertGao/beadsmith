//! Built-in palette registry (display order matches Flutter `palette_registry.dart`).

use crate::contract::DEFAULT_PALETTE_ID;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PaletteEntry {
    pub id: &'static str,
    pub brand: &'static str,
    /// Bundle filename stem (`{asset_stem}.json` in app resources).
    pub asset_stem: &'static str,
}

pub const BUILTIN_PALETTES: &[PaletteEntry] = &[
    PaletteEntry {
        id: "mard",
        brand: "MARD",
        asset_stem: "mard",
    },
    PaletteEntry {
        id: "artkal_s",
        brand: "Artkal S",
        asset_stem: "artkal_s",
    },
    PaletteEntry {
        id: "artkal_a",
        brand: "Artkal A",
        asset_stem: "artkal_a",
    },
    PaletteEntry {
        id: "artkal_c",
        brand: "Artkal C",
        asset_stem: "artkal_c",
    },
    PaletteEntry {
        id: "artkal_m",
        brand: "Artkal M",
        asset_stem: "artkal_m",
    },
    PaletteEntry {
        id: "artkal_r",
        brand: "Artkal R",
        asset_stem: "artkal_r",
    },
    PaletteEntry {
        id: "hama",
        brand: "Hama Midi",
        asset_stem: "hama",
    },
    PaletteEntry {
        id: "hama_maxi",
        brand: "Hama Maxi",
        asset_stem: "hama_maxi",
    },
    PaletteEntry {
        id: "hama_mini",
        brand: "Hama Mini",
        asset_stem: "hama_mini",
    },
    PaletteEntry {
        id: "perler",
        brand: "Perler",
        asset_stem: "perler",
    },
    PaletteEntry {
        id: "perler_caps",
        brand: "Perler Caps",
        asset_stem: "perler_caps",
    },
    PaletteEntry {
        id: "perler_mini",
        brand: "Perler Mini",
        asset_stem: "perler_mini",
    },
    PaletteEntry {
        id: "nabbi",
        brand: "Nabbi",
        asset_stem: "nabbi",
    },
    PaletteEntry {
        id: "yant",
        brand: "Yant",
        asset_stem: "yant",
    },
];

pub fn entry_by_id(id: &str) -> Option<&'static PaletteEntry> {
    BUILTIN_PALETTES.iter().find(|e| e.id == id)
}

pub fn entry_or_default(id: &str) -> &'static PaletteEntry {
    entry_by_id(id).unwrap_or_else(|| entry_by_id(DEFAULT_PALETTE_ID).expect("mard exists"))
}
