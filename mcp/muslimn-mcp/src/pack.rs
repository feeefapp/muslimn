//! Finding the pack and verifying it before anything reads it.
//!
//! The release public keys are embedded at build time from `core/muslimn-pack/release_keys.json`, the
//! same file the app build uses. [`Pack::open`] checks the manifest signature and the database hash,
//! so a pack that opens is a pack that chains back to a trusted key.

use std::path::Path;

use muslimn_pack::{Pack, Verifier};

/// The release keys file, embedded at build time.
const RELEASE_KEYS_JSON: &str = include_str!("../../../core/muslimn-pack/release_keys.json");

/// The result of trying to open the pack: either a verified pack, or the reason there is none.
pub enum PackState {
    /// Verified and open.
    Ready(Box<Pack>),
    /// Not available; the text says why and is shown to the assistant in tool errors.
    Unavailable(String),
}

/// A verifier trusting the embedded release keys, plus the public development key when `dev_key`
/// is set (only possible in a build with the `dev-key` feature).
///
/// # Errors
///
/// A message if the embedded keys are malformed, or `dev_key` is set in a build without the feature.
pub fn verifier(dev_key: bool) -> Result<Verifier, String> {
    let keys = embedded_release_keys()?;
    let verifier = Verifier::from_hex_keys(&keys).map_err(|e| format!("release keys: {e}"))?;
    if !dev_key {
        return Ok(verifier);
    }
    #[cfg(feature = "dev-key")]
    {
        Ok(verifier.trusting(muslimn_pack::build::dev_signing_key().verifying_key()))
    }
    #[cfg(not(feature = "dev-key"))]
    {
        let _ = verifier;
        Err("this build cannot trust the development key (build with --features dev-key)".into())
    }
}

/// The public keys listed in the embedded `release_keys.json`.
fn embedded_release_keys() -> Result<Vec<String>, String> {
    let doc: serde_json::Value = serde_json::from_str(RELEASE_KEYS_JSON)
        .map_err(|e| format!("embedded release_keys.json: {e}"))?;
    let keys = doc
        .get("keys")
        .and_then(serde_json::Value::as_array)
        .ok_or("embedded release_keys.json has no keys list")?;
    keys.iter()
        .map(|k| {
            k.get("public")
                .and_then(serde_json::Value::as_str)
                .map(str::to_owned)
                .ok_or_else(|| "embedded release_keys.json: a key has no public field".to_owned())
        })
        .collect()
}

/// Opens and fully verifies the pack in `dir` (`None` means no pack was configured).
#[must_use]
pub fn open(dir: Option<&Path>, dev_key: bool) -> PackState {
    let Some(dir) = dir else {
        return PackState::Unavailable(
            "no pack configured (pass --pack <dir> or set MUSLIMN_PACK)".into(),
        );
    };
    let verifier = match verifier(dev_key) {
        Ok(v) => v,
        Err(e) => return PackState::Unavailable(e),
    };
    match Pack::open(dir, &verifier) {
        Ok(pack) => PackState::Ready(Box::new(pack)),
        Err(e) => PackState::Unavailable(format!(
            "the pack at {} failed verification or could not be read: {e}",
            dir.display()
        )),
    }
}

/// Opens and verifies every edition pack under `dir`: each subdirectory holds one installed edition
/// (`manifest.json`, `manifest.sig`, `<id>.db`). An edition that fails verification is skipped and
/// reported in the second half of the result, never served.
#[must_use]
pub fn open_editions(dir: &Path, dev_key: bool) -> (Vec<Pack>, Vec<String>) {
    let verifier = match verifier(dev_key) {
        Ok(v) => v,
        Err(e) => return (Vec::new(), vec![e]),
    };
    let mut packs = Vec::new();
    let mut problems = Vec::new();
    let Ok(read) = std::fs::read_dir(dir) else {
        return (packs, vec![format!("cannot read {}", dir.display())]);
    };
    let mut dirs: Vec<_> = read
        .filter_map(Result::ok)
        .map(|e| e.path())
        .filter(|p| p.is_dir())
        .collect();
    dirs.sort();
    for sub in dirs {
        match Pack::open(&sub, &verifier) {
            Ok(p) => packs.push(p),
            Err(e) => problems.push(format!("{}: {e}", sub.display())),
        }
    }
    (packs, problems)
}
