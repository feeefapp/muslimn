//! Calculation methods: the twilight angles and fixed adjustments each authority publishes.

use serde::{Deserialize, Serialize};

use crate::error::Error;
use crate::geo::Coordinates;

/// A prayer-time calculation method (an authority's convention).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
#[non_exhaustive]
pub enum Method {
    /// Algerian Ministry of Religious Affairs and Wakfs: Fajr 18°, Isha 17°.
    Algeria,
    /// Muslim World League: Fajr 18°, Isha 17°.
    MuslimWorldLeague,
    /// Egyptian General Authority of Survey: Fajr 19.5°, Isha 17.5°.
    Egyptian,
    /// University of Islamic Sciences, Karachi: Fajr 18°, Isha 18°.
    Karachi,
    /// Umm al-Qura University, Makkah: Fajr 18.5°, Isha 90 minutes after Maghrib.
    UmmAlQura,
    /// Gulf Region (Dubai): Fajr 18.2°, Isha 18.2°.
    Dubai,
    /// Kuwait: Fajr 18°, Isha 17.5°.
    Kuwait,
    /// Qatar: Fajr 18°, Isha 90 minutes after Maghrib.
    Qatar,
    /// Majlis Ugama Islam Singapura: Fajr 20°, Isha 18°.
    Singapore,
    /// Institute of Geophysics, University of Tehran: Fajr 17.7°, Isha 14°, Maghrib 4.5°.
    Tehran,
    /// Diyanet, Turkey: Fajr 18°, Isha 17°, with the Diyanet's fixed minute adjustments.
    Turkey,
    /// Islamic Society of North America: Fajr 15°, Isha 15°.
    NorthAmerica,
}

impl Method {
    /// Every supported method, in a stable order for menus and the pack table.
    pub const ALL: [Method; 12] = [
        Method::Algeria,
        Method::MuslimWorldLeague,
        Method::Egyptian,
        Method::Karachi,
        Method::UmmAlQura,
        Method::Dubai,
        Method::Kuwait,
        Method::Qatar,
        Method::Singapore,
        Method::Tehran,
        Method::Turkey,
        Method::NorthAmerica,
    ];

    /// Stable machine id (`snake_case`), the same string used in JSON.
    #[must_use]
    pub fn id(self) -> &'static str {
        match self {
            Method::Algeria => "algeria",
            Method::MuslimWorldLeague => "muslim_world_league",
            Method::Egyptian => "egyptian",
            Method::Karachi => "karachi",
            Method::UmmAlQura => "umm_al_qura",
            Method::Dubai => "dubai",
            Method::Kuwait => "kuwait",
            Method::Qatar => "qatar",
            Method::Singapore => "singapore",
            Method::Tehran => "tehran",
            Method::Turkey => "turkey",
            Method::NorthAmerica => "north_america",
        }
    }

    /// Parses an id from [`Method::id`].
    #[must_use]
    pub fn from_id(id: &str) -> Option<Self> {
        Self::ALL.into_iter().find(|m| m.id() == id)
    }
}

/// How Asr is determined: the shadow-length convention.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Asr {
    /// Shadow equals the object's height (Shafi'i, Maliki, Hanbali, Ja'fari).
    #[default]
    Standard,
    /// Shadow equals twice the object's height (Hanafi).
    Hanafi,
}

impl Asr {
    pub(super) fn shadow_length(self) -> f64 {
        match self {
            Asr::Standard => 1.0,
            Asr::Hanafi => 2.0,
        }
    }
}

/// Bound for Fajr and Isha where the twilight angles may never be reached (summer, high latitudes).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum HighLatitudeRule {
    /// Fajr no earlier than half the night before sunrise; Isha no later than half the night after sunset.
    #[default]
    MiddleOfTheNight,
    /// One seventh of the night.
    SeventhOfTheNight,
    /// Night fraction proportional to the twilight angle (angle / 60).
    TwilightAngle,
}

impl HighLatitudeRule {
    /// The rule most authorities recommend: seventh of the night above 48° latitude, else the
    /// middle of the night.
    #[must_use]
    pub fn recommended(at: Coordinates) -> Self {
        if at.latitude().abs() > 48.0 {
            HighLatitudeRule::SeventhOfTheNight
        } else {
            HighLatitudeRule::MiddleOfTheNight
        }
    }
}

/// How computed seconds become published minutes.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Rounding {
    /// To the nearest minute (30 seconds rounds up).
    #[default]
    Nearest,
    /// Up to the next minute (cautious: never early).
    Up,
    /// Keep seconds.
    None,
}

/// How Isha is determined.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum IshaRule {
    /// Sun this many degrees below the horizon.
    Angle(f64),
    /// A fixed number of minutes after Maghrib (Umm al-Qura, Qatar).
    AfterMaghrib(u32),
}

/// Whole-minute offsets added to each prayer.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
pub struct Adjustments {
    /// Minutes added to Fajr.
    pub fajr: i32,
    /// Minutes added to sunrise.
    pub sunrise: i32,
    /// Minutes added to Dhuhr.
    pub dhuhr: i32,
    /// Minutes added to Asr.
    pub asr: i32,
    /// Minutes added to Maghrib.
    pub maghrib: i32,
    /// Minutes added to Isha.
    pub isha: i32,
}

impl Adjustments {
    const ZERO: Self = Self {
        fajr: 0,
        sunrise: 0,
        dhuhr: 0,
        asr: 0,
        maghrib: 0,
        isha: 0,
    };
}

/// Everything the calculation needs besides date and place. Build with [`Params::for_method`]
/// and change fields as needed; every field is public and documented.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Params {
    /// The method these parameters came from.
    pub method: Method,
    /// Sun depression for Fajr, degrees.
    pub fajr_angle: f64,
    /// Isha rule.
    pub isha: IshaRule,
    /// Sun depression for Maghrib, only for methods that define one (Tehran).
    pub maghrib_angle: Option<f64>,
    /// Asr convention.
    pub asr: Asr,
    /// Fajr/Isha bound for high latitudes.
    pub high_latitude: HighLatitudeRule,
    /// Offsets that belong to the method (the authority's own tuning).
    pub method_adjustments: Adjustments,
    /// The user's manual offsets, added on top of the method's.
    pub adjustments: Adjustments,
    /// Rounding of the published times.
    pub rounding: Rounding,
}

impl Params {
    /// The parameters an authority publishes for `method`, with standard Asr and the
    /// middle-of-the-night high-latitude bound.
    #[must_use]
    pub fn for_method(method: Method) -> Self {
        let (fajr_angle, isha, maghrib_angle) = match method {
            Method::Algeria | Method::MuslimWorldLeague | Method::Turkey => {
                (18.0, IshaRule::Angle(17.0), None)
            }
            Method::Egyptian => (19.5, IshaRule::Angle(17.5), None),
            Method::Karachi => (18.0, IshaRule::Angle(18.0), None),
            Method::UmmAlQura => (18.5, IshaRule::AfterMaghrib(90), None),
            Method::Dubai => (18.2, IshaRule::Angle(18.2), None),
            Method::Kuwait => (18.0, IshaRule::Angle(17.5), None),
            Method::Qatar => (18.0, IshaRule::AfterMaghrib(90), None),
            Method::Singapore => (20.0, IshaRule::Angle(18.0), None),
            Method::Tehran => (17.7, IshaRule::Angle(14.0), Some(4.5)),
            Method::NorthAmerica => (15.0, IshaRule::Angle(15.0), None),
        };
        let method_adjustments = match method {
            Method::MuslimWorldLeague
            | Method::Egyptian
            | Method::Karachi
            | Method::NorthAmerica => Adjustments {
                dhuhr: 1,
                ..Adjustments::ZERO
            },
            Method::Singapore => Adjustments {
                dhuhr: 1,
                ..Adjustments::ZERO
            },
            Method::Dubai => Adjustments {
                sunrise: -3,
                dhuhr: 3,
                asr: 3,
                maghrib: 3,
                ..Adjustments::ZERO
            },
            Method::Turkey => Adjustments {
                sunrise: -7,
                dhuhr: 5,
                asr: 4,
                maghrib: 7,
                ..Adjustments::ZERO
            },
            Method::Algeria
            | Method::UmmAlQura
            | Method::Kuwait
            | Method::Qatar
            | Method::Tehran => Adjustments::ZERO,
        };
        Self {
            method,
            fajr_angle,
            isha,
            maghrib_angle,
            asr: Asr::Standard,
            high_latitude: HighLatitudeRule::MiddleOfTheNight,
            method_adjustments,
            adjustments: Adjustments::ZERO,
            rounding: if method == Method::Singapore {
                Rounding::Up
            } else {
                Rounding::Nearest
            },
        }
    }

    /// Checks the numeric fields are sane.
    ///
    /// # Errors
    ///
    /// [`Error::InvalidParameter`] naming the offending field.
    pub fn validate(&self) -> Result<(), Error> {
        let angle_ok = |a: f64| a.is_finite() && (0.0..=30.0).contains(&a);
        if !angle_ok(self.fajr_angle) {
            return Err(Error::InvalidParameter(
                "fajr_angle must be within 0..=30 degrees",
            ));
        }
        match self.isha {
            IshaRule::Angle(a) if !angle_ok(a) => {
                return Err(Error::InvalidParameter(
                    "isha angle must be within 0..=30 degrees",
                ));
            }
            IshaRule::AfterMaghrib(m) if m > 240 => {
                return Err(Error::InvalidParameter(
                    "isha interval must be at most 240 minutes",
                ));
            }
            _ => {}
        }
        if self.maghrib_angle.is_some_and(|a| !angle_ok(a)) {
            return Err(Error::InvalidParameter(
                "maghrib_angle must be within 0..=30 degrees",
            ));
        }
        Ok(())
    }

    /// Replaces the high-latitude bound with the recommended one for `at`.
    #[must_use]
    pub fn with_recommended_high_latitude(mut self, at: Coordinates) -> Self {
        self.high_latitude = HighLatitudeRule::recommended(at);
        self
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_method_validates_and_round_trips() {
        for m in Method::ALL {
            Params::for_method(m).validate().unwrap();
            assert_eq!(Method::from_id(m.id()), Some(m));
            let json = serde_json::to_string(&m).unwrap();
            assert_eq!(
                json,
                format!("\"{}\"", m.id()),
                "serde name must equal id()"
            );
        }
        assert_eq!(Method::from_id("nope"), None);
    }

    #[test]
    fn algeria_uses_18_and_17() {
        let p = Params::for_method(Method::Algeria);
        assert_eq!(p.fajr_angle, 18.0);
        assert_eq!(p.isha, IshaRule::Angle(17.0));
    }

    #[test]
    fn validation_rejects_nonsense() {
        let mut p = Params::for_method(Method::Egyptian);
        p.fajr_angle = -1.0;
        assert!(p.validate().is_err());
        p.fajr_angle = f64::NAN;
        assert!(p.validate().is_err());
        let mut q = Params::for_method(Method::UmmAlQura);
        q.isha = IshaRule::AfterMaghrib(10_000);
        assert!(q.validate().is_err());
    }

    #[test]
    fn recommended_high_latitude() {
        let oslo = Coordinates::new(59.9, 10.7).unwrap();
        let algiers = Coordinates::new(36.7, 3.0).unwrap();
        assert_eq!(
            HighLatitudeRule::recommended(oslo),
            HighLatitudeRule::SeventhOfTheNight
        );
        assert_eq!(
            HighLatitudeRule::recommended(algiers),
            HighLatitudeRule::MiddleOfTheNight
        );
    }
}
