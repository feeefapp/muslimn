//! Errors the bridge reports to the shell.

use serde::Serialize;

/// A failed call. `code` is stable and meant for the shell's logic; `message` is for logs.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, thiserror::Error)]
#[error("{code}: {message}")]
pub struct BridgeError {
    /// `bad_request`, `unknown_method`, `not_found`, `no_pack`, `polar`, `core`, `pack`,
    /// `bad_signature`, `downgrade` or `internal`.
    pub code: &'static str,
    /// Human-readable detail in English.
    pub message: String,
}

impl BridgeError {
    pub(crate) fn new(code: &'static str, message: impl Into<String>) -> Self {
        Self {
            code,
            message: message.into(),
        }
    }

    pub(crate) fn bad(message: impl Into<String>) -> Self {
        Self::new("bad_request", message)
    }
}

impl From<deen_core::Error> for BridgeError {
    fn from(e: deen_core::Error) -> Self {
        let code = match e {
            deen_core::Error::PolarDayOrNight => "polar",
            _ => "core",
        };
        Self::new(code, e.to_string())
    }
}

impl From<deen_pack::Error> for BridgeError {
    fn from(e: deen_pack::Error) -> Self {
        let code = match e {
            deen_pack::Error::NotFound(_) => "not_found",
            deen_pack::Error::InvalidArgument(_) => "bad_request",
            deen_pack::Error::BadSignature { .. } => "bad_signature",
            deen_pack::Error::Downgrade { .. } => "downgrade",
            _ => "pack",
        };
        Self::new(code, e.to_string())
    }
}

impl From<serde_json::Error> for BridgeError {
    fn from(e: serde_json::Error) -> Self {
        Self::bad(e.to_string())
    }
}
