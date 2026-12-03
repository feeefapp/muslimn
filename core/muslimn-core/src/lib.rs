//! Pure Muslimn logic: prayer times, qibla, magnetic declination and Arabic text normalization.
//!
//! This crate does no I/O, spawns no threads and has no global mutable state, so the same code
//! runs in the Flutter app (through a bridge), the MCP server and WebAssembly. Packs (SQLite) live in
//! the separate `muslimn-pack` crate for the same reason.
//!
//! # Conventions
//!
//! - Angles are degrees, distances meters, instants Unix seconds in UTC ([`UnixSeconds`]).
//! - Civil dates are [`Date`] values. The core never reads the system clock or time zone: callers
//!   pass the date and convert instants to local time themselves.
//! - Every fallible function returns [`Error`]; nothing panics on bad input.
//!
//! # Modules
//!
//! | Module | What |
//! |---|---|
//! | [`prayer`] | Prayer times for any place and date, with the common calculation methods |
//! | [`qibla`] | Bearing and distance to the Kaaba, compass arrow helper |
//! | [`magnetic`] | World Magnetic Model declination, to turn compass headings into true headings |
//! | [`geo`] | Coordinates, great-circle distance and bearing |
//! | [`calendar`] | Civil dates, Julian day, weekday |
//! | [`hijri`] | The tabular Islamic civil calendar (a rule, not an announcement) |
//! | [`text`] | Arabic normalization for search |

pub mod calendar;
pub mod error;
pub mod geo;
pub mod hijri;
pub mod magnetic;
pub mod prayer;
pub mod qibla;
pub mod text;

pub use calendar::{Date, Weekday};
pub use error::Error;
pub use geo::Coordinates;
pub use hijri::HijriDate;

/// An instant as seconds since 1970-01-01T00:00:00Z.
pub type UnixSeconds = i64;
