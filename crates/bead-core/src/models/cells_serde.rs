//! JSON serialization for pattern cells (palette index or empty).

use serde::ser::{SerializeSeq, Serializer};

pub const EMPTY_ALPHA_THRESHOLD: u8 = 128;

pub fn serialize_cells<S>(cells: &[Option<u16>], serializer: S) -> Result<S::Ok, S::Error>
where
    S: Serializer,
{
    let mut seq = serializer.serialize_seq(Some(cells.len()))?;
    for cell in cells {
        match cell {
            Some(idx) => seq.serialize_element(idx)?,
            None => seq.serialize_element(&serde_json::Value::Null)?,
        }
    }
    seq.end()
}
