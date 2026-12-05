//! Reading a map pack: the roads, coastline and places inside a box.

use rusqlite::params;
use serde::{Deserialize, Serialize};

use crate::error::Error;
use crate::manifest::PackKind;
use crate::reader::Pack;

/// Grid cells per degree of a map pack (cells are 0.5 degree).
pub const MAP_CELLS_PER_DEGREE: f64 = 2.0;

/// Feature layers.
pub mod layer {
    /// Main roads; `class` 0 motorway, 1 trunk, 2 primary, 3 secondary.
    pub const ROAD: u8 = 0;
    /// Coastline, one polyline per way.
    pub const COAST: u8 = 1;
    /// Named places, one point; `class` 0 city, 1 town, 2 village.
    pub const PLACE: u8 = 2;
}

/// Coordinates are stored in 1e-5 degrees.
const SCALE: f64 = 100_000.0;

/// The most features one query returns.
pub const MAX_FEATURES: usize = 20_000;

/// The grid cell of a coordinate.
#[must_use]
#[allow(clippy::cast_possible_truncation)] // a coordinate times 2 is within i32
pub fn map_cell(degrees: f64) -> i32 {
    (degrees * MAP_CELLS_PER_DEGREE).floor() as i32
}

/// One map feature: a polyline (or a single point for a place).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct MapFeature {
    /// See [`layer`].
    pub layer: u8,
    /// Class inside the layer.
    pub class: u8,
    /// Name as mapped (places only).
    pub name: Option<String>,
    /// Arabic name (places only).
    pub name_ar: Option<String>,
    /// French name (places only).
    pub name_fr: Option<String>,
    /// `[lat, lon]` pairs.
    pub points: Vec<[f64; 2]>,
}

/// Encodes points as `i32` pairs in 1e-5 degrees.
#[must_use]
#[allow(clippy::cast_possible_truncation)] // coordinates times 1e5 are within i32
pub fn encode_points(points: &[[f64; 2]]) -> Vec<u8> {
    let mut out = Vec::with_capacity(points.len() * 8);
    for [lat, lon] in points {
        out.extend_from_slice(&((lat * SCALE).round() as i32).to_le_bytes());
        out.extend_from_slice(&((lon * SCALE).round() as i32).to_le_bytes());
    }
    out
}

/// Decodes what [`encode_points`] wrote.
#[must_use]
pub fn decode_points(bytes: &[u8]) -> Vec<[f64; 2]> {
    let (pairs, _) = bytes.as_chunks::<8>();
    pairs
        .iter()
        .map(|c| {
            let lat = i32::from_le_bytes([c[0], c[1], c[2], c[3]]);
            let lon = i32::from_le_bytes([c[4], c[5], c[6], c[7]]);
            [f64::from(lat) / SCALE, f64::from(lon) / SCALE]
        })
        .collect()
}

impl Pack {
    /// The features whose box touches the given box, at most [`MAX_FEATURES`]. Roads of class
    /// above `road_max` and places of class above `place_max` are left out, so a zoomed-out view
    /// gets only the biggest ones.
    ///
    /// # Errors
    ///
    /// [`Error::Invalid`] if this is not a map pack or the box is out of range or inverted,
    /// [`Error::Sqlite`] on database errors.
    pub fn map_features(
        &self,
        (min_lat, min_lon, max_lat, max_lon): (f64, f64, f64, f64),
        road_max: u8,
        place_max: u8,
    ) -> Result<Vec<MapFeature>, Error> {
        if self.manifest().kind != PackKind::Map {
            return Err(Error::Invalid(format!(
                "pack {:?} is not a map pack",
                self.manifest().id
            )));
        }
        if !(-90.0..=90.0).contains(&min_lat)
            || !(-90.0..=90.0).contains(&max_lat)
            || !(-180.0..=180.0).contains(&min_lon)
            || !(-180.0..=180.0).contains(&max_lon)
            || min_lat > max_lat
            || min_lon > max_lon
        {
            return Err(Error::Invalid("map box out of range".into()));
        }
        let mut stmt = self.conn().prepare_cached(
            "SELECT DISTINCT f.id, f.layer, f.class, f.name, f.name_ar, f.name_fr, f.geom
             FROM feature_cell c JOIN feature f ON f.id = c.feature_id
             WHERE c.cell_lat BETWEEN ?1 AND ?2 AND c.cell_lon BETWEEN ?3 AND ?4
               AND f.max_lat >= ?5 AND f.min_lat <= ?6 AND f.max_lon >= ?7 AND f.min_lon <= ?8
               AND ((f.layer = 0 AND f.class <= ?9) OR f.layer = 1 OR (f.layer = 2 AND f.class <= ?10))
             ORDER BY f.id
             LIMIT ?11",
        )?;
        let rows = stmt.query_map(
            params![
                map_cell(min_lat),
                map_cell(max_lat),
                map_cell(min_lon),
                map_cell(max_lon),
                min_lat,
                max_lat,
                min_lon,
                max_lon,
                road_max,
                place_max,
                MAX_FEATURES as i64
            ],
            |row| {
                let geom: Vec<u8> = row.get(6)?;
                Ok(MapFeature {
                    layer: row.get(1)?,
                    class: row.get(2)?,
                    name: row.get(3)?,
                    name_ar: row.get(4)?,
                    name_fr: row.get(5)?,
                    points: decode_points(&geom),
                })
            },
        )?;
        Ok(rows.collect::<Result<Vec<_>, _>>()?)
    }
}
