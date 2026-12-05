//! Reading a mosques pack: the nearest mosques to a point.

use muslimn_core::geo::{Coordinates, distance_m, initial_bearing_deg};
use rusqlite::{Row, params};
use serde::{Deserialize, Serialize};

use crate::error::Error;
use crate::manifest::PackKind;
use crate::reader::Pack;

/// Grid cells per degree (cells are 0.1 degree).
pub const CELLS_PER_DEGREE: f64 = 10.0;

/// The grid cell of a coordinate.
#[must_use]
#[allow(clippy::cast_possible_truncation)] // a coordinate times 10 is within i32
pub fn cell(degrees: f64) -> i32 {
    (degrees * CELLS_PER_DEGREE).floor() as i32
}

/// A mosque as OpenStreetMap maps it.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Mosque {
    /// OSM element, `node/123` or `way/456`.
    pub osm: String,
    /// Latitude in degrees (a way is reduced to the mean of its nodes).
    pub lat: f64,
    /// Longitude in degrees.
    pub lon: f64,
    /// `name` tag.
    pub name: Option<String>,
    /// `name:ar` tag.
    pub name_ar: Option<String>,
    /// `name:fr` tag.
    pub name_fr: Option<String>,
    /// `name:en` tag.
    pub name_en: Option<String>,
}

/// A mosque with its distance and direction from the query point.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct NearMosque {
    /// The mosque.
    #[serde(flatten)]
    pub mosque: Mosque,
    /// Great-circle distance in meters.
    pub distance_m: f64,
    /// Initial bearing from the query point, degrees clockwise from true north.
    pub bearing_deg: f64,
}

fn mosque_from(row: &Row<'_>) -> rusqlite::Result<Mosque> {
    Ok(Mosque {
        osm: row.get(0)?,
        lat: row.get(1)?,
        lon: row.get(2)?,
        name: row.get(3)?,
        name_ar: row.get(4)?,
        name_fr: row.get(5)?,
        name_en: row.get(6)?,
    })
}

impl Pack {
    /// The `limit` mosques nearest to (`lat`, `lon`) within `max_km`, nearest first. It reads the
    /// grid cells around the point ring by ring and stops once no farther ring can hold a closer
    /// mosque than the ones found.
    ///
    /// # Errors
    ///
    /// [`Error::Invalid`] if this is not a mosques pack or the coordinates are out of range,
    /// [`Error::Sqlite`] on database errors.
    pub fn nearest_mosques(
        &self,
        lat: f64,
        lon: f64,
        limit: usize,
        max_km: f64,
    ) -> Result<Vec<NearMosque>, Error> {
        if self.manifest().kind != PackKind::Mosques {
            return Err(Error::Invalid(format!(
                "pack {:?} is not a mosques pack",
                self.manifest().id
            )));
        }
        let here = Coordinates::new(lat, lon).map_err(|e| Error::Invalid(e.to_string()))?;
        let limit = limit.clamp(1, 100);
        let (c_lat, c_lon) = (cell(lat), cell(lon));
        // A ring of cells r away is at least (r - 1) cells from the point. A cell is 0.1 degrees:
        // about 11.1 km of latitude, but only that times cos(latitude) of longitude, so the
        // narrower side sets how far a ring is guaranteed to be.
        let cell_km = 11.132 * lat.to_radians().cos().abs().max(0.05);
        #[allow(clippy::cast_possible_truncation)] // clamped to 1..=120
        let max_ring = (max_km / cell_km).ceil().clamp(1.0, 120.0) as i32;
        let mut stmt = self.conn().prepare_cached(
            "SELECT osm, lat, lon, name, name_ar, name_fr, name_en FROM mosque
             WHERE cell_lat = ?1 AND cell_lon = ?2",
        )?;
        let mut found: Vec<NearMosque> = Vec::new();
        for ring in 0..=max_ring {
            for dy in -ring..=ring {
                for dx in -ring..=ring {
                    if dy.abs().max(dx.abs()) != ring {
                        continue;
                    }
                    let rows = stmt.query_map(params![c_lat + dy, c_lon + dx], mosque_from)?;
                    for m in rows {
                        let m = m?;
                        let there = Coordinates::new(m.lat, m.lon)
                            .map_err(|e| Error::Invalid(e.to_string()))?;
                        let d = distance_m(here, there);
                        if d <= max_km * 1000.0 {
                            found.push(NearMosque {
                                bearing_deg: initial_bearing_deg(here, there),
                                distance_m: d,
                                mosque: m,
                            });
                        }
                    }
                }
            }
            found.sort_by(|a, b| a.distance_m.total_cmp(&b.distance_m));
            found.truncate(limit);
            let guaranteed = f64::from((ring - 1).max(0)) * cell_km * 1000.0;
            if found.len() == limit && found.last().is_some_and(|m| m.distance_m <= guaranteed) {
                break;
            }
        }
        Ok(found)
    }
}
