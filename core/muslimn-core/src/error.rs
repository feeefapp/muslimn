//! The single error type of the crate.

/// Everything that can go wrong in `muslimn-core`. Small and `Copy`-free on purpose: it crosses FFI
/// boundaries as a code plus a message.
#[derive(Debug, Clone, PartialEq, thiserror::Error)]
#[non_exhaustive]
pub enum Error {
    /// Latitude or longitude is not a finite number inside its range.
    #[error("invalid coordinates: latitude {latitude}, longitude {longitude}")]
    InvalidCoordinates {
        /// Offending latitude.
        latitude: f64,
        /// Offending longitude.
        longitude: f64,
    },
    /// The year, month and day do not form a real date in the supported range.
    #[error("invalid date: {0}")]
    InvalidDate(String),
    /// The sun does not rise or set that day at that place (polar day or night), so the
    /// angle-based times cannot be computed. The caller should pick a high-latitude fallback.
    #[error("the sun does not rise or set on this date at this latitude")]
    PolarDayOrNight,
    /// A calculation parameter is out of range (for example a negative angle).
    #[error("invalid parameter: {0}")]
    InvalidParameter(&'static str),
    /// The date is outside the validity window of the magnetic model.
    #[error("date {year:.2} is outside the magnetic model validity window {from:.0}..{to:.0}")]
    OutsideModelValidity {
        /// Requested decimal year.
        year: f64,
        /// First valid decimal year.
        from: f64,
        /// Last valid decimal year.
        to: f64,
    },
}
