//! Direction and distance to the Kaaba.
//!
//! The bearing is the initial great-circle (shortest path) bearing, which is what the Qibla
//! direction means. A phone compass measures *magnetic* north, so the app must add the local
//! declination from [`crate::magnetic`] before pointing an arrow; [`arrow_rotation_deg`] does that.

use serde::{Deserialize, Serialize};

use crate::geo::{self, Coordinates, KAABA};

/// Closer than this to the Kaaba the bearing is meaningless (you are inside the Haram).
pub const AT_KAABA_RADIUS_M: f64 = 100.0;

/// Direction and distance from a place to the Kaaba.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Qibla {
    /// Degrees clockwise from **true** north, in `[0, 360)`.
    pub bearing_deg: f64,
    /// Great-circle distance in meters.
    pub distance_m: f64,
}

impl Qibla {
    /// True when the place is within [`AT_KAABA_RADIUS_M`] of the Kaaba and the bearing is not
    /// meaningful. The UI should say "you are at the Kaaba" instead of showing an arrow.
    #[must_use]
    pub fn is_at_kaaba(&self) -> bool {
        self.distance_m < AT_KAABA_RADIUS_M
    }
}

/// Qibla bearing and distance from `from`.
#[must_use]
pub fn qibla(from: Coordinates) -> Qibla {
    Qibla {
        bearing_deg: geo::initial_bearing_deg(from, KAABA),
        distance_m: geo::distance_m(from, KAABA),
    }
}

/// How far to rotate an on-screen arrow (degrees, clockwise, `-180..180`) so it points at the Kaaba.
///
/// `heading_magnetic_deg` is the device heading as the compass reports it (relative to magnetic
/// north) and `declination_deg` the magnetic declination at the location (east positive).
/// A value near 0 means the phone is pointing at the Qibla.
#[must_use]
pub fn arrow_rotation_deg(
    qibla_bearing_deg: f64,
    heading_magnetic_deg: f64,
    declination_deg: f64,
) -> f64 {
    let heading_true = heading_magnetic_deg + declination_deg;
    geo::signed_deg(qibla_bearing_deg - heading_true)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn c(lat: f64, lon: f64) -> Coordinates {
        Coordinates::new(lat, lon).unwrap()
    }

    #[test]
    fn algiers_points_south_east() {
        // Published qibla tables give about 105 degrees for Algiers (east, south of east).
        // Exact agreement with the adhan reference is pinned in tests/conformance.rs.
        let q = qibla(c(36.7538, 3.0588));
        assert!((q.bearing_deg - 105.0).abs() < 1.0, "{}", q.bearing_deg);
    }

    #[test]
    fn new_york_points_north_east() {
        let q = qibla(c(40.7128, -74.0060));
        assert!((q.bearing_deg - 58.5).abs() < 1.0, "{}", q.bearing_deg);
    }

    #[test]
    fn at_kaaba_flag() {
        assert!(qibla(KAABA).is_at_kaaba());
        assert!(!qibla(c(21.5, 39.8)).is_at_kaaba());
    }

    #[test]
    fn arrow_rotation_accounts_for_declination() {
        // Facing true east (90) with a compass that reads 88 because declination is +2 east:
        // qibla 90 means we are aligned.
        let r = arrow_rotation_deg(90.0, 88.0, 2.0);
        assert!(r.abs() < 1e-9, "{r}");
        // Facing north, qibla east: rotate 90 right.
        assert!((arrow_rotation_deg(90.0, 0.0, 0.0) - 90.0).abs() < 1e-9);
        // Shortest way round.
        assert!((arrow_rotation_deg(10.0, 350.0, 0.0) - 20.0).abs() < 1e-9);
        assert!((arrow_rotation_deg(350.0, 10.0, 0.0) + 20.0).abs() < 1e-9);
    }
}
