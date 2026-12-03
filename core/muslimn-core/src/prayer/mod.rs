//! Prayer times.
//!
//! ```
//! use muslimn_core::{Coordinates, Date};
//! use muslimn_core::prayer::{Method, Params, prayer_times};
//!
//! let algiers = Coordinates::new(36.7538, 3.0588)?;
//! let times = prayer_times(Date::new(2026, 12, 2)?, algiers, &Params::for_method(Method::Algeria))?;
//! // Instants are Unix seconds in UTC: convert to local time in the app.
//! assert!(times.fajr < times.sunrise && times.sunrise < times.dhuhr);
//! assert!(times.dhuhr < times.asr && times.asr < times.maghrib && times.maghrib < times.isha);
//! # Ok::<(), muslimn_core::Error>(())
//! ```
//!
//! # How it works
//!
//! The sun's position comes from Meeus's low-precision series (module `solar`, private); each prayer is the
//! moment the sun reaches a given altitude. Fajr and Isha use the method's twilight angle, bounded
//! by the high-latitude rule so they never fall absurdly far from sunrise and sunset. The result is
//! checked against the `adhan` reference library in `conformance/prayer-times.json`.
//!
//! The `date` is the civil date at the place (the date a person there would read on a calendar).
//! Instants are always UTC, so no time-zone database is needed here.

mod method;
mod solar;

use serde::{Deserialize, Serialize};

pub use method::{Adjustments, Asr, HighLatitudeRule, IshaRule, Method, Params, Rounding};

use crate::UnixSeconds;
use crate::calendar::Date;
use crate::error::Error;
use crate::geo::Coordinates;
use solar::SolarTime;

/// Longest range [`prayer_times_range`] accepts.
pub const MAX_RANGE_DAYS: u32 = 400;

/// One of the six timings of the day.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Prayer {
    /// Dawn prayer.
    Fajr,
    /// Sunrise (not a prayer; ends the Fajr window).
    Sunrise,
    /// Noon prayer.
    Dhuhr,
    /// Afternoon prayer.
    Asr,
    /// Sunset prayer.
    Maghrib,
    /// Night prayer.
    Isha,
}

impl Prayer {
    /// All six in chronological order.
    pub const ALL: [Prayer; 6] = [
        Prayer::Fajr,
        Prayer::Sunrise,
        Prayer::Dhuhr,
        Prayer::Asr,
        Prayer::Maghrib,
        Prayer::Isha,
    ];

    /// True for the five obligatory prayers (everything except sunrise).
    #[must_use]
    pub fn is_obligatory(self) -> bool {
        self != Prayer::Sunrise
    }
}

/// The day's times as UTC instants.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub struct PrayerTimes {
    /// The civil date these times belong to.
    pub date: Date,
    /// Fajr.
    pub fajr: UnixSeconds,
    /// Sunrise.
    pub sunrise: UnixSeconds,
    /// Dhuhr.
    pub dhuhr: UnixSeconds,
    /// Asr.
    pub asr: UnixSeconds,
    /// Astronomical sunset, before any Maghrib adjustment.
    pub sunset: UnixSeconds,
    /// Maghrib.
    pub maghrib: UnixSeconds,
    /// Isha.
    pub isha: UnixSeconds,
}

impl PrayerTimes {
    /// The instant for one prayer.
    #[must_use]
    pub fn time(&self, prayer: Prayer) -> UnixSeconds {
        match prayer {
            Prayer::Fajr => self.fajr,
            Prayer::Sunrise => self.sunrise,
            Prayer::Dhuhr => self.dhuhr,
            Prayer::Asr => self.asr,
            Prayer::Maghrib => self.maghrib,
            Prayer::Isha => self.isha,
        }
    }

    /// The six timings in chronological order.
    #[must_use]
    pub fn all(&self) -> [(Prayer, UnixSeconds); 6] {
        Prayer::ALL.map(|p| (p, self.time(p)))
    }

    /// The timing that started most recently at `now`, or `None` before Fajr.
    #[must_use]
    pub fn current(&self, now: UnixSeconds) -> Option<Prayer> {
        self.all()
            .into_iter()
            .rev()
            .find(|&(_, t)| now >= t)
            .map(|(p, _)| p)
    }

    /// The next timing strictly after `now` today, or `None` after Isha.
    #[must_use]
    pub fn next(&self, now: UnixSeconds) -> Option<(Prayer, UnixSeconds)> {
        self.all().into_iter().find(|&(_, t)| t > now)
    }
}

/// The two Sunnah night markers, derived from today's Maghrib and tomorrow's Fajr.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub struct SunnahTimes {
    /// Midpoint between Maghrib and the next Fajr.
    pub middle_of_the_night: UnixSeconds,
    /// Start of the last third of that night (the best time for night prayer and du'a).
    pub last_third_of_the_night: UnixSeconds,
}

/// Night markers between `today`'s Maghrib and `tomorrow`'s Fajr, rounded to the nearest minute.
#[must_use]
pub fn sunnah_times(today: &PrayerTimes, tomorrow: &PrayerTimes) -> SunnahTimes {
    #[allow(clippy::cast_precision_loss, clippy::cast_possible_truncation)]
    let at = |fraction: f64| {
        let night = (tomorrow.fajr - today.maghrib) as f64;
        round(
            today.maghrib + (night * fraction).floor() as i64,
            Rounding::Nearest,
        )
    };
    SunnahTimes {
        middle_of_the_night: at(0.5),
        last_third_of_the_night: at(2.0 / 3.0),
    }
}

/// Computes the day's times at `at` for civil date `date`.
///
/// # Errors
///
/// - [`Error::InvalidParameter`] if `params` fails [`Params::validate`].
/// - [`Error::PolarDayOrNight`] when the sun does not rise or set on `date` (or the day after, which
///   the night length needs). Callers should offer a fallback such as the nearest day or latitude.
pub fn prayer_times(date: Date, at: Coordinates, params: &Params) -> Result<PrayerTimes, Error> {
    params.validate()?;
    let tomorrow = date.add_days(1)?;
    let solar = SolarTime::new(date, at);
    let solar_tomorrow = SolarTime::new(tomorrow, at);

    let midnight = date.unix_midnight_utc();
    let midnight_tomorrow = tomorrow.unix_midnight_utc();

    let (Some(sunrise), Some(sunset), Some(sunrise_tomorrow), Some(dhuhr)) = (
        hours_to_instant(midnight, solar.sunrise),
        hours_to_instant(midnight, solar.sunset),
        hours_to_instant(midnight_tomorrow, solar_tomorrow.sunrise),
        hours_to_instant(midnight, solar.transit),
    ) else {
        return Err(Error::PolarDayOrNight);
    };
    let asr = hours_to_instant(midnight, solar.afternoon(params.asr.shadow_length()))
        .ok_or(Error::PolarDayOrNight)?;

    #[allow(clippy::cast_precision_loss)]
    let night = (sunrise_tomorrow - sunset) as f64;

    // Fajr: the twilight angle, but never earlier than the high-latitude bound before sunrise.
    let (portion_fajr, portion_isha) = night_portions(params);
    let fajr_angle_time = hours_to_instant(midnight, solar.hour_angle(-params.fajr_angle, false));
    let safe_fajr = offset_floor(sunrise, -portion_fajr * night);
    let fajr = match fajr_angle_time {
        Some(t) if t >= safe_fajr => t,
        _ => safe_fajr,
    };

    // Isha: fixed interval after sunset, or the twilight angle bounded like Fajr.
    let isha = match params.isha {
        IshaRule::AfterMaghrib(minutes) => sunset + i64::from(minutes) * 60,
        IshaRule::Angle(angle) => {
            let angle_time = hours_to_instant(midnight, solar.hour_angle(-angle, true));
            let safe_isha = offset_floor(sunset, portion_isha * night);
            match angle_time {
                Some(t) if t <= safe_isha => t,
                _ => safe_isha,
            }
        }
    };

    // Maghrib is sunset, unless the method defines a (later) angle that still falls before Isha.
    let mut maghrib = sunset;
    if let Some(angle) = params.maghrib_angle
        && let Some(t) = hours_to_instant(midnight, solar.hour_angle(-angle, true))
        && sunset < t
        && isha > t
    {
        maghrib = t;
    }

    let (m, u) = (params.method_adjustments, params.adjustments);
    let minutes = |a: i32, b: i32| (i64::from(a) + i64::from(b)) * 60;
    let r = params.rounding;
    Ok(PrayerTimes {
        date,
        fajr: round(fajr + minutes(m.fajr, u.fajr), r),
        sunrise: round(sunrise + minutes(m.sunrise, u.sunrise), r),
        dhuhr: round(dhuhr + minutes(m.dhuhr, u.dhuhr), r),
        asr: round(asr + minutes(m.asr, u.asr), r),
        sunset: round(sunset, r),
        maghrib: round(maghrib + minutes(m.maghrib, u.maghrib), r),
        isha: round(isha + minutes(m.isha, u.isha), r),
    })
}

/// Times for `days` consecutive dates starting at `start`.
///
/// This is what the notification planner and the "next 7 days" screen call.
///
/// # Errors
///
/// [`Error::InvalidParameter`] if `days` is 0 or above [`MAX_RANGE_DAYS`], or any error of
/// [`prayer_times`] for one of the days.
pub fn prayer_times_range(
    start: Date,
    days: u32,
    at: Coordinates,
    params: &Params,
) -> Result<Vec<PrayerTimes>, Error> {
    if days == 0 || days > MAX_RANGE_DAYS {
        return Err(Error::InvalidParameter("days must be within 1..=400"));
    }
    (0..days)
        .map(|i| prayer_times(start.add_days(i64::from(i))?, at, params))
        .collect()
}

/// Night fractions bounding Fajr and Isha: `(fajr, isha)`.
fn night_portions(params: &Params) -> (f64, f64) {
    match params.high_latitude {
        HighLatitudeRule::MiddleOfTheNight => (0.5, 0.5),
        HighLatitudeRule::SeventhOfTheNight => (1.0 / 7.0, 1.0 / 7.0),
        HighLatitudeRule::TwilightAngle => {
            let isha_angle = match params.isha {
                IshaRule::Angle(a) => a,
                IshaRule::AfterMaghrib(_) => 0.0,
            };
            (params.fajr_angle / 60.0, isha_angle / 60.0)
        }
    }
}

/// `instant + seconds`, floored to a whole second.
fn offset_floor(instant: UnixSeconds, seconds: f64) -> UnixSeconds {
    #[allow(clippy::cast_precision_loss, clippy::cast_possible_truncation)]
    {
        (instant as f64 + seconds).floor() as UnixSeconds
    }
}

/// Converts "UTC hours since `midnight`" to an instant, splitting into whole hours, minutes and
/// seconds the same way the reference implementation does so results agree to the second.
/// `None` for NaN or infinite input (the event does not exist).
fn hours_to_instant(midnight: UnixSeconds, hours: f64) -> Option<UnixSeconds> {
    if !hours.is_finite() {
        return None;
    }
    let h = hours.floor();
    let m = ((hours - h) * 60.0).floor();
    let s = ((hours - (h + m / 60.0)) * 3600.0).floor();
    #[allow(clippy::cast_possible_truncation)]
    Some(midnight + (h as i64) * 3600 + (m as i64) * 60 + s as i64)
}

fn round(instant: UnixSeconds, rounding: Rounding) -> UnixSeconds {
    let seconds = instant.rem_euclid(60);
    match rounding {
        Rounding::None => instant,
        Rounding::Nearest if seconds >= 30 => instant + (60 - seconds),
        Rounding::Nearest => instant - seconds,
        Rounding::Up if seconds == 0 => instant,
        Rounding::Up => instant + (60 - seconds),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn d(y: i32, m: u8, day: u8) -> Date {
        Date::new(y, m, day).unwrap()
    }

    fn algiers() -> Coordinates {
        Coordinates::new(36.7538, 3.0588).unwrap()
    }

    fn hhmm(t: UnixSeconds, offset_min: i64) -> String {
        let local = t + offset_min * 60;
        let s = local.rem_euclid(86_400);
        format!("{:02}:{:02}", s / 3600, (s % 3600) / 60)
    }

    #[test]
    fn algiers_winter_day_is_plausible() {
        // Algeria is UTC+1 all year. Early December in Algiers: Fajr about 06:10, Dhuhr about 12:37,
        // sunset about 17:32. Exact minutes are pinned by the adhan vectors in tests/conformance.rs.
        let t = prayer_times(
            d(2026, 12, 2),
            algiers(),
            &Params::for_method(Method::Algeria),
        )
        .unwrap();
        let local: Vec<_> = t.all().iter().map(|&(_, i)| hhmm(i, 60)).collect();
        assert!(
            ("06:05".."06:16").contains(&local[0].as_str()),
            "fajr {local:?}"
        );
        assert!(
            ("12:33".."12:41").contains(&local[2].as_str()),
            "dhuhr {local:?}"
        );
        assert!(
            ("17:28".."17:37").contains(&local[4].as_str()),
            "maghrib {local:?}"
        );
    }

    #[test]
    fn times_are_ordered_for_every_method_and_season() {
        for method in Method::ALL {
            for (m, day) in [(3, 20), (6, 21), (9, 23), (12, 21)] {
                let p = Params::for_method(method);
                let t = prayer_times(d(2026, m, day), algiers(), &p).unwrap();
                let all = t.all();
                assert!(
                    all.windows(2).all(|w| w[0].1 < w[1].1),
                    "{method:?} {m}-{day}: {all:?}"
                );
            }
        }
    }

    #[test]
    fn hanafi_asr_is_later() {
        let mut p = Params::for_method(Method::Algeria);
        let standard = prayer_times(d(2026, 12, 2), algiers(), &p).unwrap().asr;
        p.asr = Asr::Hanafi;
        let hanafi = prayer_times(d(2026, 12, 2), algiers(), &p).unwrap().asr;
        assert!(hanafi > standard);
    }

    #[test]
    fn user_adjustments_add_minutes() {
        let mut p = Params::for_method(Method::Algeria);
        let base = prayer_times(d(2026, 12, 2), algiers(), &p).unwrap();
        p.adjustments.dhuhr = 3;
        p.adjustments.isha = -2;
        let tuned = prayer_times(d(2026, 12, 2), algiers(), &p).unwrap();
        assert_eq!(tuned.dhuhr, base.dhuhr + 180);
        assert_eq!(tuned.isha, base.isha - 120);
        assert_eq!(tuned.fajr, base.fajr);
    }

    #[test]
    fn umm_al_qura_isha_is_90_minutes_after_maghrib() {
        let makkah = Coordinates::new(21.4225, 39.8262).unwrap();
        let t = prayer_times(
            d(2026, 12, 2),
            makkah,
            &Params::for_method(Method::UmmAlQura),
        )
        .unwrap();
        assert_eq!(t.isha - t.maghrib, 90 * 60);
    }

    #[test]
    fn polar_night_is_an_error_not_garbage() {
        let tromso = Coordinates::new(69.65, 18.96).unwrap();
        let r = prayer_times(
            d(2026, 12, 21),
            tromso,
            &Params::for_method(Method::MuslimWorldLeague),
        );
        assert_eq!(r, Err(Error::PolarDayOrNight));
    }

    #[test]
    fn high_latitude_bounds_fajr_and_isha() {
        // Oslo in June: the sun never gets 18 degrees below the horizon. Times must still exist and be ordered.
        let oslo = Coordinates::new(59.9139, 10.7522).unwrap();
        let p = Params::for_method(Method::MuslimWorldLeague).with_recommended_high_latitude(oslo);
        let t = prayer_times(d(2026, 6, 21), oslo, &p).unwrap();
        assert!(t.fajr < t.sunrise && t.sunset < t.isha);
        // Seventh of the night: Fajr within a couple of hours of sunrise.
        assert!(t.sunrise - t.fajr < 3 * 3600, "{}", t.sunrise - t.fajr);
    }

    #[test]
    fn range_matches_single_days() {
        let p = Params::for_method(Method::Algeria);
        let range = prayer_times_range(d(2026, 12, 30), 5, algiers(), &p).unwrap();
        assert_eq!(range.len(), 5);
        for (i, t) in range.iter().enumerate() {
            let single =
                prayer_times(d(2026, 12, 30).add_days(i as i64).unwrap(), algiers(), &p).unwrap();
            assert_eq!(*t, single);
        }
        assert_eq!(range[2].date, d(2027, 1, 1));
        assert!(prayer_times_range(d(2026, 1, 1), 0, algiers(), &p).is_err());
        assert!(prayer_times_range(d(2026, 1, 1), 401, algiers(), &p).is_err());
    }

    #[test]
    fn current_and_next() {
        let t = prayer_times(
            d(2026, 12, 2),
            algiers(),
            &Params::for_method(Method::Algeria),
        )
        .unwrap();
        assert_eq!(t.current(t.fajr - 1), None);
        assert_eq!(t.next(t.fajr - 1), Some((Prayer::Fajr, t.fajr)));
        assert_eq!(t.current(t.fajr), Some(Prayer::Fajr));
        assert_eq!(t.next(t.fajr), Some((Prayer::Sunrise, t.sunrise)));
        assert_eq!(t.current(t.isha + 5), Some(Prayer::Isha));
        assert_eq!(t.next(t.isha), None);
    }

    #[test]
    fn rounding_modes() {
        assert_eq!(round(100, Rounding::None), 100);
        assert_eq!(round(120 + 29, Rounding::Nearest), 120);
        assert_eq!(round(120 + 30, Rounding::Nearest), 180);
        assert_eq!(round(120 + 1, Rounding::Up), 180);
        assert_eq!(round(120, Rounding::Up), 120);
        assert_eq!(round(-70, Rounding::Nearest), -60);
    }

    #[test]
    fn sunnah_night_markers() {
        let p = Params::for_method(Method::Algeria);
        let today = prayer_times(d(2026, 12, 2), algiers(), &p).unwrap();
        let tomorrow = prayer_times(d(2026, 12, 3), algiers(), &p).unwrap();
        let s = sunnah_times(&today, &tomorrow);
        assert!(today.isha < s.middle_of_the_night);
        assert!(s.middle_of_the_night < s.last_third_of_the_night);
        assert!(s.last_third_of_the_night < tomorrow.fajr);
    }

    #[test]
    fn leap_day_works() {
        assert!(
            prayer_times(
                d(2028, 2, 29),
                algiers(),
                &Params::for_method(Method::Algeria)
            )
            .is_ok()
        );
    }

    #[test]
    fn date_line_neighbours_stay_on_their_civil_date() {
        // Auckland (UTC+13 in December) and Honolulu (UTC-10): Dhuhr must fall on the requested local day.
        let auckland = Coordinates::new(-36.85, 174.76).unwrap();
        let t = prayer_times(
            d(2026, 12, 2),
            auckland,
            &Params::for_method(Method::MuslimWorldLeague),
        )
        .unwrap();
        let local = t.dhuhr + 13 * 3600;
        assert_eq!(local.div_euclid(86_400), d(2026, 12, 2).days_since_epoch());
        let honolulu = Coordinates::new(21.31, -157.86).unwrap();
        let t = prayer_times(
            d(2026, 12, 2),
            honolulu,
            &Params::for_method(Method::MuslimWorldLeague),
        )
        .unwrap();
        let local = t.dhuhr - 10 * 3600;
        assert_eq!(local.div_euclid(86_400), d(2026, 12, 2).days_since_epoch());
    }
}
