//! The C ABI that UI shells (Flutter today) use to reach `muslimn-core` and `muslimn-pack`.
//!
//! One function in, one function out: the shell sends a JSON request and gets a JSON answer.
//!
//! ```text
//! request   {"method": "qibla.compute", "params": {"latitude": 36.75, "longitude": 3.06, "date": "2026-12-02"}}
//! success   {"ok": {"bearing_deg": 105.4, ...}}
//! failure   {"error": {"code": "bad_request", "message": "..."}}
//! ```
//!
//! Why JSON and not generated bindings: the surface is small (about twenty calls), every call takes
//! well under a millisecond, the same protocol works from Dart, Swift, Kotlin, a browser worker or a
//! test, and there is no code generator to keep in sync. The methods and their shapes are listed in
//! `docs/bridge.md`. All logic lives in [`call`], which is safe Rust and unit tested; the only
//! `unsafe` in the workspace is the pointer handling in the private `ffi` module.
//!
//! The bridge holds a little state (the trusted signing keys and the packs that are open), kept
//! behind a mutex, so calls may come from any thread.

mod api;
mod error;
pub mod ffi;
mod state;

pub use error::BridgeError;

/// Runs one request and returns the JSON answer. Never panics: a bug inside a handler comes back
/// as an `internal` error.
#[must_use]
pub fn call(request_json: &str) -> String {
    api::handle(request_json)
}
