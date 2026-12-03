//! Coordinates and spherical geometry on the WGS-84 mean sphere.
//!
//! Great-circle formulas on a sphere are accurate to about 0.3% for distance and a fraction of a
//! degree for bearing, far below what a phone compass can resolve.

use serde::{Deserialize, Serialize};

use crate::error::Error;

/// Mean Earth radius in meters (IUGG).
pub const EARTH_RADIUS_M: f64 = 6_371_008.8;

/// A validated point on Earth.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
#[serde(try_from = "RawCoordinates", into = "RawCoordinates")]
pub struct Coordinates {
    latitude: f64,
    longitude: f64,
}

#[derive(Serialize, Deserialize)]
struct RawCoordinates {
    latitude: f64,
    longitude: f64,
}

impl TryFrom<RawCoordinates> for Coordinates {
    type Error = Error;
    fn try_from(raw: RawCoordinates) -> Result<Self, Error> {
        Coordinates::new(raw.latitude, raw.longitude)
    }
}

impl From<Coordinates> for RawCoordinates {
    fn from(c: Coordinates) -> Self {
        RawCoordinates {
            latitude: c.latitude,
            longitude: c.longitude,
        }
    }
}

impl Coordinates {
    /// Creates coordinates, rejecting NaN, infinities and out-of-range values.
    ///
    /// Latitude must be in `-90..=90` and longitude in `-180..=180` degrees.
    ///
    /// # Errors
    ///
    /// [`Error::InvalidCoordinates`] when either value is out of range or not finite.
    pub fn new(latitude: f64, longitude: f64) -> Result<Self, Error> {
        let ok = latitude.is_finite()
            && longitude.is_finite()
            && (-90.0..=90.0).contains(&latitude)
            && (-180.0..=180.0).contains(&longitude);
        if ok {
            Ok(Self {
                latitude,
                longitude,
            })
        } else {
            Err(Error::InvalidCoordinates {
                latitude,
                longitude,
            })
        }
    }

    /// Latitude in degrees, north positive.
    #[must_use]
    pub fn latitude(&self) -> f64 {
        self.latitude
    }

    /// Longitude in degrees, east positive.
    #[must_use]
    pub fn longitude(&self) -> f64 {
        self.longitude
    }
}

/// The Kaaba, Makkah (center of the Masjid al-Haram). Same point the `adhan` reference library
/// uses, so qibla bearings are comparable.
pub const KAABA: Coordinates = Coordinates {
    latitude: 21.4225241,
    longitude: 39.8261818,
};

/// Great-circle distance in meters (haversine).
#[must_use]
pub fn distance_m(a: Coordinates, b: Coordinates) -> f64 {
    let (phi1, phi2) = (a.latitude.to_radians(), b.latitude.to_radians());
    let dphi = phi2 - phi1;
    let dlambda = (b.longitude - a.longitude).to_radians();
    let h = (dphi / 2.0).sin().powi(2) + phi1.cos() * phi2.cos() * (dlambda / 2.0).sin().powi(2);
    2.0 * EARTH_RADIUS_M * h.sqrt().min(1.0).asin()
}

/// Initial great-circle bearing from `from` to `to`, in degrees clockwise from true north,
/// in `[0, 360)`. Meaningless (returns 0) when both points coincide.
#[must_use]
pub fn initial_bearing_deg(from: Coordinates, to: Coordinates) -> f64 {
    let (phi1, phi2) = (from.latitude.to_radians(), to.latitude.to_radians());
    let dlambda = (to.longitude - from.longitude).to_radians();
    let y = dlambda.sin() * phi2.cos();
    let x = phi1.cos() * phi2.sin() - phi1.sin() * phi2.cos() * dlambda.cos();
    normalize_deg(y.atan2(x).to_degrees())
}

/// Wraps an angle into `[0, 360)`.
#[must_use]
pub fn normalize_deg(angle: f64) -> f64 {
    angle - 360.0 * (angle / 360.0).floor()
}

/// Wraps an angle into `[-180, 180)`: the signed shortest rotation.
#[must_use]
pub fn signed_deg(angle: f64) -> f64 {
    normalize_deg(angle + 180.0) - 180.0
}

#[cfg(test)]
mod tests {
    use super::*;

    fn c(lat: f64, lon: f64) -> Coordinates {
        Coordinates::new(lat, lon).unwrap()
    }

    #[test]
    fn rejects_bad_coordinates() {
        for (lat, lon) in [
            (91.0, 0.0),
            (-91.0, 0.0),
            (0.0, 181.0),
            (f64::NAN, 0.0),
            (0.0, f64::INFINITY),
        ] {
            assert!(Coordinates::new(lat, lon).is_err(), "{lat},{lon}");
        }
        assert!(Coordinates::new(90.0, -180.0).is_ok());
    }

    #[test]
    fn serde_validates() {
        let ok: Coordinates =
            serde_json::from_str(r#"{"latitude":36.7,"longitude":3.05}"#).unwrap();
        assert_eq!(ok.latitude(), 36.7);
        assert!(serde_json::from_str::<Coordinates>(r#"{"latitude":120,"longitude":0}"#).is_err());
    }

    #[test]
    fn known_distance_algiers_to_kaaba() {
        // Algiers (36.7538, 3.0588) to Makkah: about 3,900 km.
        let d = distance_m(c(36.7538, 3.0588), KAABA) / 1000.0;
        assert!((3_900.0..4_000.0).contains(&d), "{d}");
    }

    #[test]
    fn bearing_cardinals() {
        assert!((initial_bearing_deg(c(0.0, 0.0), c(10.0, 0.0)) - 0.0).abs() < 1e-9);
        assert!((initial_bearing_deg(c(0.0, 0.0), c(0.0, 10.0)) - 90.0).abs() < 1e-9);
        assert!((initial_bearing_deg(c(0.0, 0.0), c(-10.0, 0.0)) - 180.0).abs() < 1e-9);
        assert!((initial_bearing_deg(c(0.0, 0.0), c(0.0, -10.0)) - 270.0).abs() < 1e-9);
    }

    #[test]
    fn angle_wrapping() {
        assert_eq!(normalize_deg(-90.0), 270.0);
        assert_eq!(normalize_deg(720.0), 0.0);
        assert_eq!(signed_deg(350.0), -10.0);
        assert_eq!(signed_deg(10.0), 10.0);
        assert_eq!(signed_deg(180.0), -180.0);
    }
}
