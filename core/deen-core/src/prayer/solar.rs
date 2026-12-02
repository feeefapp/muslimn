//! Solar position and the hour-angle solver behind prayer times.
//!
//! Formulas are from Jean Meeus, *Astronomical Algorithms* (2nd ed.), the same source the widely
//! used `adhan` libraries cite, with the page numbers kept in comments. Accuracy is about a
//! second for sunrise and transit at moderate latitudes, which is far below the one-minute
//! resolution prayer times are published at.
//!
//! All "hours" below are UTC hours counted from 00:00 UTC of the requested civil date. They may be
//! negative or above 24 when the local solar day straddles a UTC midnight (e.g. Isha in Alaska).

use crate::calendar::Date;
use crate::geo::{Coordinates, normalize_deg};

/// Wraps to `[0, 360)`.
fn unwind(angle: f64) -> f64 {
    normalize_deg(angle)
}

/// Wraps `num` into `[0, max)`.
fn normalize_to_scale(num: f64, max: f64) -> f64 {
    num - max * (num / max).floor()
}

/// Brings an angle difference into `[-180, 180]`.
fn quadrant_shift(angle: f64) -> f64 {
    if (-180.0..=180.0).contains(&angle) {
        angle
    } else {
        angle - 360.0 * (angle / 360.0).round()
    }
}

/// Meeus ch. 3: interpolation from three equidistant values.
fn interpolate(y2: f64, y1: f64, y3: f64, n: f64) -> f64 {
    let (a, b) = (y2 - y1, y3 - y2);
    let c = b - a;
    y2 + n / 2.0 * (a + b + n * c)
}

/// Same as [`interpolate`] for angles that wrap at 360 degrees.
fn interpolate_angles(y2: f64, y1: f64, y3: f64, n: f64) -> f64 {
    let (a, b) = (unwind(y2 - y1), unwind(y3 - y2));
    let c = b - a;
    y2 + n / 2.0 * (a + b + n * c)
}

/// The sun's apparent equatorial coordinates at one instant.
#[derive(Debug, Clone, Copy)]
struct SolarCoordinates {
    /// Degrees.
    declination: f64,
    /// Degrees, `[0, 360)`.
    right_ascension: f64,
    /// Degrees: hour angle of the vernal equinox.
    apparent_sidereal_time: f64,
}

impl SolarCoordinates {
    /// Coordinates at Julian day `jd` (Meeus ch. 25, 22, 12).
    fn at(jd: f64) -> Self {
        let t = (jd - 2_451_545.0) / 36_525.0;
        let t2 = t * t;
        let t3 = t2 * t;

        // Mean longitudes and the lunar node (p. 163, 144).
        let l0 = unwind(280.466_456_7 + 36_000.769_83 * t + 0.000_303_2 * t2);
        let lp = unwind(218.3165 + 481_267.881_3 * t);
        let omega = unwind(125.044_52 - 1_934.136_261 * t + 0.002_070_8 * t2 + t3 / 450_000.0);

        // Apparent solar longitude (p. 164).
        let m = unwind(357.529_11 + 35_999.050_29 * t - 0.000_153_7 * t2).to_radians();
        let center = (1.914_602 - 0.004_817 * t - 0.000_014 * t2) * m.sin()
            + (0.019_993 - 0.000_101 * t) * (2.0 * m).sin()
            + 0.000_289 * (3.0 * m).sin();
        let omega_apparent = 125.04 - 1_934.136 * t;
        let lambda = unwind(l0 + center - 0.005_69 - 0.004_78 * omega_apparent.to_radians().sin())
            .to_radians();

        // Obliquity (p. 147, 165) and nutation (p. 144).
        let eps0 = 23.439_291 - 0.013_004_167 * t - 0.000_000_163_9 * t2 + 0.000_000_503_6 * t3;
        let eps_app = (eps0 + 0.002_56 * omega_apparent.to_radians().cos()).to_radians();
        let (l0r, lpr, or) = (l0.to_radians(), lp.to_radians(), omega.to_radians());
        let d_psi = -17.2 / 3600.0 * or.sin()
            - 1.32 / 3600.0 * (2.0 * l0r).sin()
            - 0.23 / 3600.0 * (2.0 * lpr).sin()
            + 0.21 / 3600.0 * (2.0 * or).sin();
        let d_eps = 9.2 / 3600.0 * or.cos()
            + 0.57 / 3600.0 * (2.0 * l0r).cos()
            + 0.1 / 3600.0 * (2.0 * lpr).cos()
            - 0.09 / 3600.0 * (2.0 * or).cos();

        // Mean sidereal time at Greenwich (p. 165).
        let theta0 = unwind(
            280.460_618_37 + 360.985_647_366_29 * (jd - 2_451_545.0) + 0.000_387_933 * t2
                - t3 / 38_710_000.0,
        );

        Self {
            declination: (eps_app.sin() * lambda.sin()).asin().to_degrees(),
            right_ascension: unwind(
                (eps_app.cos() * lambda.sin())
                    .atan2(lambda.cos())
                    .to_degrees(),
            ),
            apparent_sidereal_time: theta0
                + d_psi * 3600.0 * (eps0 + d_eps).to_radians().cos() / 3600.0,
        }
    }
}

/// Sun events for one civil date at one place, as UTC hours from 00:00 UTC of that date.
///
/// A field is NaN when the event does not exist (polar day or night); callers check with
/// `is_nan()` before converting.
#[derive(Debug, Clone, Copy)]
pub(super) struct SolarTime {
    observer: Coordinates,
    solar: SolarCoordinates,
    prev: SolarCoordinates,
    next: SolarCoordinates,
    approx_transit: f64,
    /// Solar noon.
    pub(super) transit: f64,
    /// Upper limb at the horizon, with standard refraction (-50 arcminutes).
    pub(super) sunrise: f64,
    /// Same, in the evening.
    pub(super) sunset: f64,
}

impl SolarTime {
    pub(super) fn new(date: Date, at: Coordinates) -> Self {
        let jd = date.julian_day();
        let (solar, prev, next) = (
            SolarCoordinates::at(jd),
            SolarCoordinates::at(jd - 1.0),
            SolarCoordinates::at(jd + 1.0),
        );
        let m0 = approximate_transit(at.longitude(), &solar);
        let mut time = Self {
            observer: at,
            solar,
            prev,
            next,
            approx_transit: m0,
            transit: 0.0,
            sunrise: 0.0,
            sunset: 0.0,
        };
        time.transit = time.corrected_transit();
        let horizon = -50.0 / 60.0;
        time.sunrise = time.hour_angle(horizon, false);
        time.sunset = time.hour_angle(horizon, true);
        time
    }

    /// Solar noon in UTC hours (Meeus p. 102).
    fn corrected_transit(&self) -> f64 {
        let m0 = self.approx_transit;
        let lw = -self.observer.longitude();
        let theta = unwind(self.solar.apparent_sidereal_time + 360.985_647 * m0);
        let a = unwind(interpolate_angles(
            self.solar.right_ascension,
            self.prev.right_ascension,
            self.next.right_ascension,
            m0,
        ));
        let h = quadrant_shift(theta - lw - a);
        (m0 + h / -360.0) * 24.0
    }

    /// UTC hour at which the sun is at altitude `angle` (degrees; negative below the horizon),
    /// before (`after_transit == false`) or after solar noon (Meeus p. 102).
    pub(super) fn hour_angle(&self, angle: f64, after_transit: bool) -> f64 {
        let lat = self.observer.latitude().to_radians();
        let lw = -self.observer.longitude();
        let d2 = self.solar.declination;
        let term1 = angle.to_radians().sin() - lat.sin() * d2.to_radians().sin();
        let term2 = lat.cos() * d2.to_radians().cos();
        let h0 = (term1 / term2).acos().to_degrees();
        let m0 = self.approx_transit;
        let m = if after_transit {
            m0 + h0 / 360.0
        } else {
            m0 - h0 / 360.0
        };
        let theta = unwind(self.solar.apparent_sidereal_time + 360.985_647 * m);
        let a = unwind(interpolate_angles(
            self.solar.right_ascension,
            self.prev.right_ascension,
            self.next.right_ascension,
            m,
        ));
        let delta = interpolate(d2, self.prev.declination, self.next.declination, m);
        let h = theta - lw - a;
        let altitude = (lat.sin() * delta.to_radians().sin()
            + lat.cos() * delta.to_radians().cos() * h.to_radians().cos())
        .asin()
        .to_degrees();
        let term3 = altitude - angle;
        let term4 = 360.0 * delta.to_radians().cos() * lat.cos() * h.to_radians().sin();
        (m + term3 / term4) * 24.0
    }

    /// UTC hour of Asr for a given shadow length (1 = Shafi'i/Maliki/Hanbali, 2 = Hanafi).
    pub(super) fn afternoon(&self, shadow_length: f64) -> f64 {
        let tangent = (self.observer.latitude() - self.solar.declination).abs();
        let inverse = shadow_length + tangent.to_radians().tan();
        let angle = (1.0 / inverse).atan().to_degrees();
        self.hour_angle(angle, true)
    }
}

/// First estimate of solar noon as a fraction of the UTC day (Meeus p. 102), shifted by a whole
/// day near the International Date Line so it lands on the requested civil date.
fn approximate_transit(longitude: f64, solar: &SolarCoordinates) -> f64 {
    let lw = -longitude;
    let m0 = normalize_to_scale(
        (solar.right_ascension + lw - solar.apparent_sidereal_time) / 360.0,
        1.0,
    );
    let expected = normalize_to_scale((12.0 - longitude / 15.0) / 24.0, 1.0);
    if m0 - expected > 0.5 {
        m0 - 1.0
    } else if expected - m0 > 0.5 {
        m0 + 1.0
    } else {
        m0
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn d(y: i32, m: u8, day: u8) -> Date {
        Date::new(y, m, day).unwrap()
    }

    #[test]
    fn solar_declination_at_known_dates() {
        // Equinox: near 0. June solstice: near +23.44. December solstice: near -23.44.
        let eq = SolarCoordinates::at(d(2026, 3, 20).julian_day() + 0.6);
        assert!(eq.declination.abs() < 0.5, "{}", eq.declination);
        let jun = SolarCoordinates::at(d(2026, 6, 21).julian_day());
        assert!(
            (jun.declination - 23.43).abs() < 0.05,
            "{}",
            jun.declination
        );
        let dec = SolarCoordinates::at(d(2026, 12, 21).julian_day());
        assert!(
            (dec.declination + 23.43).abs() < 0.05,
            "{}",
            dec.declination
        );
    }

    #[test]
    fn transit_near_local_noon_in_algiers() {
        let algiers = Coordinates::new(36.7538, 3.0588).unwrap();
        let t = SolarTime::new(d(2026, 12, 2), algiers);
        // Early December the sun runs about 10.5 minutes ahead of the clock (equation of time), and
        // Algiers sits 3.06 degrees east of Greenwich: solar noon is near 11:37 UTC.
        assert!((11.55..11.70).contains(&t.transit), "{}", t.transit);
        assert!(t.sunrise < t.transit && t.transit < t.sunset);
    }

    #[test]
    fn polar_night_gives_nan_sunrise() {
        let tromso = Coordinates::new(69.65, 18.96).unwrap();
        let t = SolarTime::new(d(2026, 12, 21), tromso);
        assert!(t.sunrise.is_nan() && t.sunset.is_nan());
    }
}
