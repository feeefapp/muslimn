//! Proleptic Gregorian civil dates, without time zones or clocks.

use std::fmt;
use std::str::FromStr;

use serde::{Deserialize, Serialize};

use crate::error::Error;

/// First supported year (the Gregorian reform).
pub const MIN_YEAR: i32 = 1583;
/// Last supported year.
pub const MAX_YEAR: i32 = 9999;

/// Day of the week, Sunday first (the order Islamic calendars and `Date.getDay()` use).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
#[allow(missing_docs)]
pub enum Weekday {
    Sunday,
    Monday,
    Tuesday,
    Wednesday,
    Thursday,
    Friday,
    Saturday,
}

impl Weekday {
    /// Sunday is 0 ... Saturday is 6.
    #[must_use]
    pub fn index(self) -> u8 {
        match self {
            Weekday::Sunday => 0,
            Weekday::Monday => 1,
            Weekday::Tuesday => 2,
            Weekday::Wednesday => 3,
            Weekday::Thursday => 4,
            Weekday::Friday => 5,
            Weekday::Saturday => 6,
        }
    }

    fn from_index(index: i64) -> Self {
        match index.rem_euclid(7) {
            0 => Weekday::Sunday,
            1 => Weekday::Monday,
            2 => Weekday::Tuesday,
            3 => Weekday::Wednesday,
            4 => Weekday::Thursday,
            5 => Weekday::Friday,
            _ => Weekday::Saturday,
        }
    }
}

/// A calendar date. Ordered chronologically. Serializes as `"YYYY-MM-DD"`.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
#[serde(try_from = "String", into = "String")]
pub struct Date {
    year: i32,
    month: u8,
    day: u8,
}

impl Date {
    /// Creates a date after checking it exists (leap years included).
    ///
    /// # Errors
    ///
    /// [`Error::InvalidDate`] for a month or day that does not exist, or a year outside
    /// [`MIN_YEAR`]`..=`[`MAX_YEAR`].
    pub fn new(year: i32, month: u8, day: u8) -> Result<Self, Error> {
        if !(MIN_YEAR..=MAX_YEAR).contains(&year) {
            return Err(Error::InvalidDate(format!(
                "year {year} outside {MIN_YEAR}..={MAX_YEAR}"
            )));
        }
        if !(1..=12).contains(&month) {
            return Err(Error::InvalidDate(format!("month {month}")));
        }
        if day == 0 || day > days_in_month(year, month) {
            return Err(Error::InvalidDate(format!(
                "{year:04}-{month:02}-{day:02} does not exist"
            )));
        }
        Ok(Self { year, month, day })
    }

    /// Year, 1583..=9999.
    #[must_use]
    pub fn year(self) -> i32 {
        self.year
    }

    /// Month, 1..=12.
    #[must_use]
    pub fn month(self) -> u8 {
        self.month
    }

    /// Day of month, 1..=31.
    #[must_use]
    pub fn day(self) -> u8 {
        self.day
    }

    /// Days since 1970-01-01 (negative before).
    #[must_use]
    pub fn days_since_epoch(self) -> i64 {
        days_from_civil(
            i64::from(self.year),
            u32::from(self.month),
            u32::from(self.day),
        )
    }

    /// The date `days` days after (or before, if negative) the epoch.
    ///
    /// # Errors
    ///
    /// [`Error::InvalidDate`] if the result leaves the supported years.
    pub fn from_days_since_epoch(days: i64) -> Result<Self, Error> {
        let (y, m, d) = civil_from_days(days);
        let year =
            i32::try_from(y).map_err(|_| Error::InvalidDate(format!("day number {days}")))?;
        // civil_from_days always yields a real month and day, so only the year range can fail.
        Self::new(
            year,
            u8::try_from(m).unwrap_or(1),
            u8::try_from(d).unwrap_or(1),
        )
    }

    /// The date `days` after this one (negative goes back).
    ///
    /// # Errors
    ///
    /// [`Error::InvalidDate`] if the result leaves the supported years.
    pub fn add_days(self, days: i64) -> Result<Self, Error> {
        Self::from_days_since_epoch(self.days_since_epoch().saturating_add(days))
    }

    /// Day of the week.
    #[must_use]
    pub fn weekday(self) -> Weekday {
        // 1970-01-01 was a Thursday (index 4).
        Weekday::from_index(self.days_since_epoch() + 4)
    }

    /// Julian day number at 00:00 UTC of this date (always ends in `.5`).
    #[must_use]
    pub fn julian_day(self) -> f64 {
        // 1970-01-01T00:00Z is JD 2440587.5. The sum is exact in f64 for any supported date.
        #[allow(clippy::cast_precision_loss)]
        let days = self.days_since_epoch() as f64;
        days + 2_440_587.5
    }

    /// Unix seconds of 00:00:00 UTC on this date.
    #[must_use]
    pub fn unix_midnight_utc(self) -> i64 {
        self.days_since_epoch() * 86_400
    }

    /// Ordinal day in the year, 1..=366 (Jan 1 is 1).
    #[must_use]
    pub fn day_of_year(self) -> u16 {
        let before: u16 = (1..self.month)
            .map(|m| u16::from(days_in_month(self.year, m)))
            .sum();
        before + u16::from(self.day)
    }
}

/// Whether `year` is a Gregorian leap year.
#[must_use]
pub fn is_leap_year(year: i32) -> bool {
    (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

/// Days in `month` (1..=12) of `year`. Returns 0 for an invalid month.
#[must_use]
pub fn days_in_month(year: i32, month: u8) -> u8 {
    match month {
        1 | 3 | 5 | 7 | 8 | 10 | 12 => 31,
        4 | 6 | 9 | 11 => 30,
        2 if is_leap_year(year) => 29,
        2 => 28,
        _ => 0,
    }
}

impl fmt::Display for Date {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{:04}-{:02}-{:02}", self.year, self.month, self.day)
    }
}

impl FromStr for Date {
    type Err = Error;

    /// Parses `YYYY-MM-DD`.
    fn from_str(s: &str) -> Result<Self, Error> {
        let bad = || Error::InvalidDate(format!("expected YYYY-MM-DD, got {s:?}"));
        let mut parts = s.split('-');
        let (y, m, d) = (
            parts.next().ok_or_else(bad)?,
            parts.next().ok_or_else(bad)?,
            parts.next().ok_or_else(bad)?,
        );
        if parts.next().is_some() || y.len() != 4 || m.len() != 2 || d.len() != 2 {
            return Err(bad());
        }
        Date::new(
            y.parse().map_err(|_| bad())?,
            m.parse().map_err(|_| bad())?,
            d.parse().map_err(|_| bad())?,
        )
    }
}

impl TryFrom<String> for Date {
    type Error = Error;
    fn try_from(s: String) -> Result<Self, Error> {
        s.parse()
    }
}

impl From<Date> for String {
    fn from(d: Date) -> String {
        d.to_string()
    }
}

// Howard Hinnant's civil-date algorithms (public domain): exact for the proleptic Gregorian calendar.
fn days_from_civil(y: i64, m: u32, d: u32) -> i64 {
    let y = if m <= 2 { y - 1 } else { y };
    let era = y.div_euclid(400);
    let yoe = y - era * 400;
    let mp = i64::from((m + 9) % 12);
    let doy = (153 * mp + 2) / 5 + i64::from(d) - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    era * 146_097 + doe - 719_468
}

fn civil_from_days(z: i64) -> (i64, u32, u32) {
    let z = z + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let y = yoe + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    let year = if m <= 2 { y + 1 } else { y };
    // m is 1..=12 and d is 1..=31 by construction.
    (
        year,
        u32::try_from(m).unwrap_or(1),
        u32::try_from(d).unwrap_or(1),
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use proptest::prelude::*;

    fn d(y: i32, m: u8, day: u8) -> Date {
        Date::new(y, m, day).unwrap()
    }

    #[test]
    fn validates() {
        assert!(Date::new(2026, 2, 29).is_err());
        assert!(Date::new(2028, 2, 29).is_ok());
        assert!(Date::new(1900, 2, 29).is_err());
        assert!(Date::new(2000, 2, 29).is_ok());
        assert!(Date::new(2026, 13, 1).is_err());
        assert!(Date::new(2026, 0, 1).is_err());
        assert!(Date::new(2026, 4, 31).is_err());
        assert!(Date::new(1500, 1, 1).is_err());
    }

    #[test]
    fn known_julian_days() {
        assert_eq!(d(2000, 1, 1).julian_day(), 2_451_544.5);
        assert_eq!(d(1970, 1, 1).julian_day(), 2_440_587.5);
        assert_eq!(d(2026, 12, 2).julian_day(), 2_461_376.5);
    }

    #[test]
    fn known_weekdays() {
        assert_eq!(d(1970, 1, 1).weekday(), Weekday::Thursday);
        assert_eq!(d(2026, 12, 2).weekday(), Weekday::Wednesday);
        assert_eq!(d(2026, 12, 4).weekday(), Weekday::Friday);
        assert_eq!(d(2000, 1, 1).weekday(), Weekday::Saturday);
        assert_eq!(d(1969, 12, 31).weekday(), Weekday::Wednesday);
    }

    #[test]
    fn day_of_year() {
        assert_eq!(d(2026, 1, 1).day_of_year(), 1);
        assert_eq!(d(2026, 12, 31).day_of_year(), 365);
        assert_eq!(d(2028, 12, 31).day_of_year(), 366);
        assert_eq!(d(2028, 3, 1).day_of_year(), 61);
    }

    #[test]
    fn string_round_trip() {
        let date = d(2026, 12, 2);
        assert_eq!(date.to_string(), "2026-12-02");
        assert_eq!("2026-12-02".parse::<Date>().unwrap(), date);
        for bad in [
            "2026-1-2",
            "2026-12",
            "2026-12-02-1",
            "abcd-ef-gh",
            "2026-02-30",
            "",
        ] {
            assert!(bad.parse::<Date>().is_err(), "{bad}");
        }
        assert_eq!(serde_json::to_string(&date).unwrap(), "\"2026-12-02\"");
        assert!(serde_json::from_str::<Date>("\"2026-02-30\"").is_err());
    }

    #[test]
    fn add_days_crosses_boundaries() {
        assert_eq!(d(2026, 12, 31).add_days(1).unwrap(), d(2027, 1, 1));
        assert_eq!(d(2028, 2, 28).add_days(1).unwrap(), d(2028, 2, 29));
        assert_eq!(d(2026, 3, 1).add_days(-1).unwrap(), d(2026, 2, 28));
        assert!(d(9999, 12, 31).add_days(1).is_err());
    }

    proptest! {
        #[test]
        fn days_round_trip(days in -141_000i64..2_932_000) {
            let date = Date::from_days_since_epoch(days).unwrap();
            prop_assert_eq!(date.days_since_epoch(), days);
        }

        #[test]
        fn weekday_advances_by_one(days in -100_000i64..2_000_000) {
            let a = Date::from_days_since_epoch(days).unwrap();
            let b = a.add_days(1).unwrap();
            prop_assert_eq!((a.weekday().index() + 1) % 7, b.weekday().index());
        }
    }
}
