//! Magnetic declination from the NOAA/BGS World Magnetic Model 2025 (WMM2025).
//!
//! Runs fully offline: the 90 spherical-harmonic coefficients are embedded in the binary
//! (`data/wmm/WMM2025.COF`, public domain). The implementation follows the model's technical
//! report: geodetic to geocentric conversion, Schmidt semi-normalized Legendre functions to
//! degree 12, secular variation, and rotation back to geodetic axes. It is tested against NOAA's
//! own test file (`conformance/wmm2025-test-values.txt`).
//!
//! The model is valid for 2025.0 to 2030.0. [`field`] refuses dates outside that window;
//! [`declination`] clamps to it, because a slightly stale declination (about 0.1° per year of
//! drift) is far better for a compass than no declination.

// Fixed-size coefficient tables indexed by (n, m) with n <= 12: every index is in range by
// construction, and the integer to float casts are tiny exact values.
#![allow(
    clippy::indexing_slicing,
    clippy::cast_precision_loss,
    clippy::cast_possible_wrap
)]

use std::sync::OnceLock;

use crate::calendar::{self, Date};
use crate::error::Error;
use crate::geo::Coordinates;

const COF: &str = include_str!("../data/wmm/WMM2025.COF");

/// First decimal year the embedded model is valid for.
pub const VALID_FROM: f64 = 2025.0;
/// Decimal year after which the embedded model is out of its validity window.
pub const VALID_TO: f64 = 2030.0;

const N_MAX: usize = 12;
const N_TERMS: usize = (N_MAX + 1) * (N_MAX + 2) / 2;

// WGS-84 ellipsoid and the model reference radius, in km.
const A_KM: f64 = 6_378.137;
const B_KM: f64 = 6_356.752_314_2;
const RE_KM: f64 = 6_371.2;

/// The geomagnetic field at a point: the numbers a compass UI cares about.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Field {
    /// Declination: angle from true north to magnetic north, degrees, east positive.
    pub declination_deg: f64,
    /// Inclination (dip), degrees, down positive.
    pub inclination_deg: f64,
    /// North component, nanotesla.
    pub x_nt: f64,
    /// East component, nanotesla.
    pub y_nt: f64,
    /// Down component, nanotesla.
    pub z_nt: f64,
    /// Horizontal intensity, nanotesla.
    pub horizontal_nt: f64,
    /// Total intensity, nanotesla.
    pub total_nt: f64,
}

struct Model {
    epoch: f64,
    g: [f64; N_TERMS],
    h: [f64; N_TERMS],
    g_dot: [f64; N_TERMS],
    h_dot: [f64; N_TERMS],
}

const fn idx(n: usize, m: usize) -> usize {
    n * (n + 1) / 2 + m
}

fn parse_model(text: &str) -> Option<Model> {
    let mut lines = text.lines();
    let epoch: f64 = lines.next()?.split_whitespace().next()?.parse().ok()?;
    let mut model = Model {
        epoch,
        g: [0.0; N_TERMS],
        h: [0.0; N_TERMS],
        g_dot: [0.0; N_TERMS],
        h_dot: [0.0; N_TERMS],
    };
    for line in lines {
        let cols: Vec<&str> = line.split_whitespace().collect();
        if cols.len() != 6 {
            break; // the `9999…` terminator lines
        }
        let n: usize = cols.first()?.parse().ok()?;
        let m: usize = cols.get(1)?.parse().ok()?;
        if n == 0 || n > N_MAX || m > n {
            return None;
        }
        let i = idx(n, m);
        *model.g.get_mut(i)? = cols.get(2)?.parse().ok()?;
        *model.h.get_mut(i)? = cols.get(3)?.parse().ok()?;
        *model.g_dot.get_mut(i)? = cols.get(4)?.parse().ok()?;
        *model.h_dot.get_mut(i)? = cols.get(5)?.parse().ok()?;
    }
    Some(model)
}

fn model() -> Result<&'static Model, Error> {
    static MODEL: OnceLock<Option<Model>> = OnceLock::new();
    MODEL
        .get_or_init(|| parse_model(COF))
        .as_ref()
        .ok_or(Error::InvalidParameter(
            "embedded WMM coefficients are corrupt",
        ))
}

/// Decimal year for a civil date (noon-agnostic: day fraction is `(day_of_year - 1) / days`).
#[must_use]
pub fn decimal_year(date: Date) -> f64 {
    let days = if calendar::is_leap_year(date.year()) {
        366.0
    } else {
        365.0
    };
    f64::from(date.year()) + f64::from(date.day_of_year() - 1) / days
}

/// The magnetic field at `at`, `altitude_km` above the WGS-84 ellipsoid, at `year` (decimal).
///
/// # Errors
///
/// [`Error::OutsideModelValidity`] if `year` is outside [`VALID_FROM`]`..`[`VALID_TO`].
pub fn field(at: Coordinates, altitude_km: f64, year: f64) -> Result<Field, Error> {
    if !(VALID_FROM..=VALID_TO).contains(&year) {
        return Err(Error::OutsideModelValidity {
            year,
            from: VALID_FROM,
            to: VALID_TO,
        });
    }
    let model = model()?;
    Ok(evaluate(model, at, altitude_km, year))
}

/// Magnetic declination in degrees (east positive) at `at` on `date`, at sea level.
///
/// Dates outside the model's validity window are clamped to its nearest edge: the answer is still
/// within a degree or two for several years past 2030, which beats showing a wrong compass.
#[must_use]
pub fn declination(at: Coordinates, date: Date) -> f64 {
    let year = decimal_year(date).clamp(VALID_FROM, VALID_TO);
    field(at, 0.0, year).map_or(0.0, |f| f.declination_deg)
}

fn evaluate(model: &Model, at: Coordinates, altitude_km: f64, year: f64) -> Field {
    // Stay off the exact poles, where the longitude is undefined and the textbook algorithm needs a
    // special case. 0.0001 degrees is about 11 m.
    let lat = at.latitude().clamp(-89.9999, 89.9999);
    let lon = at.longitude();

    // Geodetic to geocentric spherical coordinates.
    let (sin_lat, cos_lat) = lat.to_radians().sin_cos();
    let (a2, b2) = (A_KM * A_KM, B_KM * B_KM);
    let rc = a2 / (a2 * cos_lat * cos_lat + b2 * sin_lat * sin_lat).sqrt();
    let xp = (rc + altitude_km) * cos_lat;
    let zp = (rc * (b2 / a2) + altitude_km) * sin_lat;
    let r = xp.hypot(zp);
    let phi_geocentric = (zp / r).asin();

    // Secular variation to the requested time.
    let dt = year - model.epoch;
    let mut g = model.g;
    let mut h = model.h;
    for i in 0..N_TERMS {
        g[i] += dt * model.g_dot[i];
        h[i] += dt * model.h_dot[i];
    }

    let (p, dp) = legendre(phi_geocentric.sin());

    let rel = RE_KM / r;
    let (lambda_sin, lambda_cos): (Vec<f64>, Vec<f64>) = (0..=N_MAX)
        .map(|m| (m as f64 * lon.to_radians()).sin_cos())
        .unzip();

    let (mut bx, mut by, mut bz) = (0.0, 0.0, 0.0);
    for n in 1..=N_MAX {
        let radial = rel.powi(i32::try_from(n + 2).unwrap_or(2));
        for m in 0..=n {
            let i = idx(n, m);
            let (sm, cm) = (lambda_sin[m], lambda_cos[m]);
            let gc_hs = g[i] * cm + h[i] * sm;
            bz -= radial * gc_hs * (n as f64 + 1.0) * p[i];
            by += radial * (g[i] * sm - h[i] * cm) * m as f64 * p[i];
            bx -= radial * gc_hs * dp[i];
        }
    }
    by /= phi_geocentric.cos();

    // Rotate from geocentric to geodetic axes: the ellipsoid normal is tilted poleward from the
    // radial direction by (geodetic latitude - geocentric latitude).
    let psi = lat.to_radians() - phi_geocentric;
    let (x, y, z) = (
        bx * psi.cos() + bz * psi.sin(),
        by,
        bz * psi.cos() - bx * psi.sin(),
    );

    let horizontal = x.hypot(y);
    Field {
        declination_deg: y.atan2(x).to_degrees(),
        inclination_deg: z.atan2(horizontal).to_degrees(),
        x_nt: x,
        y_nt: y,
        z_nt: z,
        horizontal_nt: horizontal,
        total_nt: horizontal.hypot(z),
    }
}

/// Schmidt semi-normalized associated Legendre functions and their derivatives with respect to
/// geocentric latitude, for `x = sin(latitude)`, up to degree [`N_MAX`].
fn legendre(x: f64) -> ([f64; N_TERMS], [f64; N_TERMS]) {
    let z = ((1.0 - x) * (1.0 + x)).sqrt();
    let mut p = [0.0; N_TERMS];
    let mut dp = [0.0; N_TERMS];
    p[0] = 1.0;

    // Unnormalized (Gauss) recursion.
    for n in 1..=N_MAX {
        for m in 0..=n {
            let i = idx(n, m);
            if n == m {
                let j = idx(n - 1, m - 1);
                p[i] = z * p[j];
                dp[i] = z * dp[j] + x * p[j];
            } else if n == 1 && m == 0 {
                let j = idx(0, 0);
                p[i] = x * p[j];
                dp[i] = x * dp[j] - z * p[j];
            } else {
                let j2 = idx(n - 1, m);
                if m + 2 > n {
                    // m == n - 1
                    p[i] = x * p[j2];
                    dp[i] = x * dp[j2] - z * p[j2];
                } else {
                    let j1 = idx(n - 2, m);
                    let (nf, mf) = (n as f64, m as f64);
                    let k = ((nf - 1.0).powi(2) - mf * mf) / ((2.0 * nf - 1.0) * (2.0 * nf - 3.0));
                    p[i] = x * p[j2] - k * p[j1];
                    dp[i] = x * dp[j2] - z * p[j2] - k * dp[j1];
                }
            }
        }
    }

    // Gauss to Schmidt semi-normalization. The derivative's sign flips because the recursion
    // differentiates with respect to colatitude.
    let mut schmidt = [0.0; N_TERMS];
    schmidt[0] = 1.0;
    for n in 1..=N_MAX {
        let nf = n as f64;
        schmidt[idx(n, 0)] = schmidt[idx(n - 1, 0)] * (2.0 * nf - 1.0) / nf;
        for m in 1..=n {
            let mf = m as f64;
            let two = if m == 1 { 2.0 } else { 1.0 };
            schmidt[idx(n, m)] =
                schmidt[idx(n, m - 1)] * ((nf - mf + 1.0) * two / (nf + mf)).sqrt();
        }
    }
    for n in 1..=N_MAX {
        for m in 0..=n {
            let i = idx(n, m);
            p[i] *= schmidt[i];
            dp[i] = -dp[i] * schmidt[i];
        }
    }
    (p, dp)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn c(lat: f64, lon: f64) -> Coordinates {
        Coordinates::new(lat, lon).unwrap()
    }

    fn d(y: i32, m: u8, day: u8) -> Date {
        Date::new(y, m, day).unwrap()
    }

    #[test]
    fn embedded_model_parses() {
        let m = model().unwrap();
        assert_eq!(m.epoch, 2025.0);
        assert_eq!(m.g[idx(1, 0)], -29351.8);
        assert_eq!(m.g_dot[idx(1, 0)], 12.0);
        assert_eq!(m.h[idx(12, 12)], 0.2);
        assert!(m.g.iter().chain(&m.h).all(|v| v.is_finite()));
    }

    #[test]
    fn decimal_year_is_monotonic_and_bounded() {
        assert_eq!(decimal_year(d(2026, 1, 1)), 2026.0);
        let mid = decimal_year(d(2026, 7, 2));
        assert!((mid - 2026.5).abs() < 0.01, "{mid}");
        assert!(decimal_year(d(2026, 12, 31)) < 2027.0);
        assert!(decimal_year(d(2028, 3, 1)) > decimal_year(d(2028, 2, 29)));
    }

    #[test]
    fn declination_in_north_africa_is_small_and_east() {
        // WMM2025: Algiers is a little east of true north (about +1.5 to +2.5 degrees).
        let dec = declination(c(36.7538, 3.0588), d(2026, 12, 2));
        assert!((1.0..3.0).contains(&dec), "{dec}");
    }

    #[test]
    fn declination_is_clamped_outside_the_window() {
        let at = c(36.7538, 3.0588);
        assert_eq!(
            declination(at, d(2035, 1, 1)),
            declination(at, d(2030, 1, 1))
        );
        assert_eq!(
            declination(at, d(2020, 1, 1)),
            declination(at, d(2025, 1, 1))
        );
    }

    #[test]
    fn field_refuses_outside_the_window() {
        let at = c(0.0, 0.0);
        assert!(matches!(
            field(at, 0.0, 2024.9),
            Err(Error::OutsideModelValidity { .. })
        ));
        assert!(matches!(
            field(at, 0.0, 2030.1),
            Err(Error::OutsideModelValidity { .. })
        ));
        assert!(field(at, 0.0, 2025.0).is_ok());
        assert!(field(at, 0.0, 2030.0).is_ok());
    }

    #[test]
    fn poles_do_not_blow_up() {
        for lat in [90.0, -90.0] {
            let f = field(c(lat, 0.0), 0.0, 2026.0).unwrap();
            assert!(
                f.declination_deg.is_finite() && f.total_nt > 40_000.0,
                "{f:?}"
            );
        }
    }
}
