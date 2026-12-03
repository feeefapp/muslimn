//! The tabular Islamic civil calendar.
//!
//! This is the arithmetic ("civil") calendar: twelve months alternating 30 and 29 days, a leap
//! day in the last month in 11 years of every 30-year cycle, epoch Friday 16 July 622 (Julian).
//! It is a rule, not an observation. Real months begin when the crescent is sighted or
//! computed, and countries differ (Algeria follows its own announcement), so the result can be a
//! day off from the local date. Callers offer a manual adjustment ([`HijriDate::from_gregorian`]
//! takes it) and must not present the result as an official date.
//!
//! The conversion is checked against ICU's `islamic-civil` calendar in `conformance/hijri.json`.

use std::fmt;

use serde::Serialize;

use crate::calendar::Date;
use crate::error::Error;

/// Julian day number of 1 Muharram 1 AH in the civil calendar (Friday 16 July 622, Julian).
const EPOCH_JDN: i64 = 1_948_440;

/// Days from the Unix epoch to Julian day number 0 offset: JDN of 1970-01-01.
const UNIX_EPOCH_JDN: i64 = 2_440_588;

/// Largest day adjustment accepted (the usual disagreement is one day, rarely two).
pub const MAX_ADJUSTMENT: i32 = 2;

/// A date in the tabular Islamic calendar. Year 1 starts in July 622.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize)]
pub struct HijriDate {
    year: i32,
    month: u8,
    day: u8,
}

impl HijriDate {
    /// Creates a date after checking it exists.
    ///
    /// # Errors
    ///
    /// [`Error::InvalidDate`] for a year before 1, a month outside 1..=12 or a day the month does
    /// not have.
    pub fn new(year: i32, month: u8, day: u8) -> Result<Self, Error> {
        if year < 1 {
            return Err(Error::InvalidDate(format!("hijri year {year}")));
        }
        if !(1..=12).contains(&month) {
            return Err(Error::InvalidDate(format!("hijri month {month}")));
        }
        if day == 0 || day > days_in_month(year, month) {
            return Err(Error::InvalidDate(format!(
                "hijri {year}-{month:02}-{day:02} does not exist"
            )));
        }
        Ok(Self { year, month, day })
    }

    /// Year (AH).
    #[must_use]
    pub fn year(self) -> i32 {
        self.year
    }

    /// Month, 1 (Muharram) ..= 12 (Dhu al-Hijjah).
    #[must_use]
    pub fn month(self) -> u8 {
        self.month
    }

    /// Day of the month, 1..=30.
    #[must_use]
    pub fn day(self) -> u8 {
        self.day
    }

    /// The Hijri date of `date`, moved by `adjust_days` (each country's announcement can differ
    /// from the rule by a day; the user sets it).
    ///
    /// # Errors
    ///
    /// [`Error::InvalidDate`] if `adjust_days` is beyond [`MAX_ADJUSTMENT`] either way or the
    /// result leaves the supported years.
    pub fn from_gregorian(date: Date, adjust_days: i32) -> Result<Self, Error> {
        if adjust_days.abs() > MAX_ADJUSTMENT {
            return Err(Error::InvalidDate(format!(
                "hijri adjustment {adjust_days} outside -{MAX_ADJUSTMENT}..={MAX_ADJUSTMENT}"
            )));
        }
        let jdn = date.days_since_epoch() + UNIX_EPOCH_JDN + i64::from(adjust_days);
        Ok(from_jdn(jdn))
    }

    /// The Gregorian date of this Hijri date (no adjustment).
    ///
    /// # Errors
    ///
    /// [`Error::InvalidDate`] if the date falls outside the Gregorian years the core supports.
    pub fn to_gregorian(self) -> Result<Date, Error> {
        Date::from_days_since_epoch(to_jdn(self.year, self.month, self.day) - UNIX_EPOCH_JDN)
    }
}

impl fmt::Display for HijriDate {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{:04}-{:02}-{:02}", self.year, self.month, self.day)
    }
}

/// Whether `year` has a leap day: 11 of every 30 years (2, 5, 7, 10, 13, 16, 18, 21, 24, 26, 29).
#[must_use]
pub fn is_leap_year(year: i32) -> bool {
    (14 + 11 * i64::from(year)).rem_euclid(30) < 11
}

/// Days in `month` (1..=12) of `year`; 0 for an invalid month. Odd months have 30 days, even
/// months 29, and the twelfth has 30 in a leap year.
#[must_use]
pub fn days_in_month(year: i32, month: u8) -> u8 {
    match month {
        1 | 3 | 5 | 7 | 9 | 11 => 30,
        12 if is_leap_year(year) => 30,
        2 | 4 | 6 | 8 | 10 | 12 => 29,
        _ => 0,
    }
}

fn to_jdn(year: i32, month: u8, day: u8) -> i64 {
    let y = i64::from(year);
    let m = i64::from(month);
    // 29.5 * (m - 1) rounded up, without floating point: 30 * ceil((m - 1) / 2) - ... equals
    // the days before the month when odd months have 30 and even months 29.
    let before_month = (59 * (m - 1) + 1) / 2;
    i64::from(day) + before_month + (y - 1) * 354 + (3 + 11 * y).div_euclid(30) + EPOCH_JDN - 1
}

fn from_jdn(jdn: i64) -> HijriDate {
    let year = (30 * (jdn - EPOCH_JDN) + 10_646).div_euclid(10_631);
    let start_of_year = to_jdn(i32_of(year), 1, 1);
    let day_of_year = jdn - start_of_year; // 0-based
    // Odd months 30, even 29: walk the twelve months (cheap, and obviously right).
    let mut month = 1_u8;
    let mut rest = day_of_year;
    while month < 12 {
        let len = i64::from(days_in_month(i32_of(year), month));
        if rest < len {
            break;
        }
        rest -= len;
        month += 1;
    }
    HijriDate {
        year: i32_of(year),
        month,
        day: u8::try_from(rest + 1).unwrap_or(1),
    }
}

fn i32_of(v: i64) -> i32 {
    i32::try_from(v).unwrap_or(i32::MAX)
}

#[cfg(test)]
#[allow(clippy::panic, clippy::unwrap_used)]
mod tests {
    use super::*;

    fn greg(y: i32, m: u8, d: u8) -> Date {
        Date::new(y, m, d).unwrap()
    }

    #[test]
    fn known_dates_match_icu_islamic_civil() {
        // Values printed by Node's ICU for the islamic-civil calendar.
        let cases = [
            ((2026, 6, 16), (1447, 12, 30)),
            ((2026, 6, 17), (1448, 1, 1)),
            ((2026, 12, 2), (1448, 6, 21)),
            ((2025, 3, 1), (1446, 9, 1)),
            ((2024, 4, 10), (1445, 10, 1)),
        ];
        for ((y, m, d), (hy, hm, hd)) in cases {
            let h = HijriDate::from_gregorian(greg(y, m, d), 0).unwrap();
            assert_eq!((h.year(), h.month(), h.day()), (hy, hm, hd), "{y}-{m}-{d}");
        }
    }

    #[test]
    fn the_epoch_is_16_july_622_julian() {
        // 16 July 622 Julian is 19 July 622 proleptic Gregorian, before the supported years, so
        // check the arithmetic through the Julian day number instead.
        assert_eq!(to_jdn(1, 1, 1), EPOCH_JDN);
        assert_eq!(from_jdn(EPOCH_JDN), HijriDate::new(1, 1, 1).unwrap());
    }

    #[test]
    fn leap_years_follow_the_thirty_year_cycle() {
        let leaps: Vec<i32> = (1..=30).filter(|y| is_leap_year(*y)).collect();
        assert_eq!(leaps, [2, 5, 7, 10, 13, 16, 18, 21, 24, 26, 29]);
    }

    #[test]
    fn month_lengths_add_up_to_354_or_355() {
        for year in 1..=60 {
            let total: u32 = (1..=12).map(|m| u32::from(days_in_month(year, m))).sum();
            assert_eq!(total, if is_leap_year(year) { 355 } else { 354 }, "{year}");
        }
    }

    #[test]
    fn every_day_round_trips_and_advances_by_one() {
        let mut day = greg(1900, 1, 1);
        let mut previous = HijriDate::from_gregorian(day, 0).unwrap();
        for _ in 0..40_000 {
            day = day.add_days(1).unwrap();
            let h = HijriDate::from_gregorian(day, 0).unwrap();
            assert_eq!(h.to_gregorian().unwrap(), day, "round trip {day}");
            // The next day is the next day of the month, or the first of the next month or year.
            let next = if previous.day() < days_in_month(previous.year(), previous.month()) {
                (previous.year(), previous.month(), previous.day() + 1)
            } else if previous.month() < 12 {
                (previous.year(), previous.month() + 1, 1)
            } else {
                (previous.year() + 1, 1, 1)
            };
            assert_eq!((h.year(), h.month(), h.day()), next, "{day}");
            previous = h;
        }
    }

    #[test]
    fn an_adjustment_moves_the_date_by_that_many_days() {
        let d = greg(2026, 12, 2);
        let base = HijriDate::from_gregorian(d, 0).unwrap();
        assert_eq!(
            HijriDate::from_gregorian(d, 1).unwrap().day(),
            base.day() + 1
        );
        assert_eq!(
            HijriDate::from_gregorian(d, -2).unwrap().day(),
            base.day() - 2
        );
    }

    #[test]
    fn adjustments_beyond_two_days_are_refused() {
        assert!(HijriDate::from_gregorian(greg(2026, 12, 2), 3).is_err());
        assert!(HijriDate::from_gregorian(greg(2026, 12, 2), -3).is_err());
    }

    #[test]
    fn impossible_dates_are_refused() {
        assert!(HijriDate::new(0, 1, 1).is_err());
        assert!(HijriDate::new(1448, 13, 1).is_err());
        assert!(HijriDate::new(1448, 2, 30).is_err());
        assert!(HijriDate::new(1447, 12, 30).is_ok(), "1447 is a leap year");
        assert!(HijriDate::new(1448, 12, 30).is_err());
    }
}
