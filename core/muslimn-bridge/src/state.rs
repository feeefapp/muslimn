//! The little state the bridge keeps between calls.

use std::collections::HashMap;
use std::sync::{Mutex, MutexGuard, OnceLock, PoisonError};

use muslimn_pack::{Pack, Verifier};

#[derive(Default)]
pub(crate) struct State {
    pub(crate) verifier: Verifier,
    pub(crate) packs: HashMap<String, Pack>,
}

static STATE: OnceLock<Mutex<State>> = OnceLock::new();

/// The global state. A handler that panicked must not take the app down with it, so a poisoned
/// lock is recovered: the data (keys and open packs) is still valid.
pub(crate) fn lock() -> MutexGuard<'static, State> {
    STATE
        .get_or_init(|| Mutex::new(State::default()))
        .lock()
        .unwrap_or_else(PoisonError::into_inner)
}
