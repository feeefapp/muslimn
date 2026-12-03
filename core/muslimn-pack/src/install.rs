//! Installing a downloaded pack: verify, decompress, swap into place atomically.

use std::io::{Read, Write};
use std::path::{Path, PathBuf};

use sha2::{Digest, Sha256};

use crate::error::Error;
use crate::manifest::Manifest;
use crate::verify::{SignatureFile, Verifier, sha256_file};

/// What to do when the pack offered is older than the one already installed.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum Downgrade {
    /// Refuse with [`Error::Downgrade`]. The default: it stops a validly signed old pack (with its
    /// known mistakes) from being replayed over a newer one.
    #[default]
    Refuse,
    /// Install it anyway. Only for an explicit, user-confirmed rollback.
    Allow,
}

/// Installs a pack into `packs_root/<id>/` and returns that directory, refusing to downgrade.
///
/// `download` is the `.db.zst` file; `manifest_bytes` and `signature_bytes` are the exact bytes of
/// `manifest.json` and `manifest.sig` as downloaded. Nothing is trusted until the signature
/// verifies; the compressed file and the decompressed database are then each checked against the
/// hashes the signed manifest pins, and decompression is capped at the manifest's size so a
/// hostile file cannot fill the disk. The final step renames a fully written directory into
/// place, so a crash or power loss never leaves a half-installed pack: the previous version, if
/// any, stays usable until the swap. A pack older than the installed one is refused (see
/// [`install_with`]); the same version reinstalls cleanly.
///
/// # Errors
///
/// [`Error::BadSignature`], [`Error::HashMismatch`], [`Error::Downgrade`], [`Error::Invalid`], or
/// [`Error::Io`].
pub fn install(
    download: &Path,
    manifest_bytes: &[u8],
    signature_bytes: &[u8],
    packs_root: &Path,
    verifier: &Verifier,
) -> Result<PathBuf, Error> {
    install_with(
        download,
        manifest_bytes,
        signature_bytes,
        packs_root,
        verifier,
        Downgrade::Refuse,
    )
}

/// [`install`] with an explicit downgrade policy.
///
/// # Errors
///
/// As [`install`]; [`Error::Downgrade`] only with [`Downgrade::Refuse`].
pub fn install_with(
    download: &Path,
    manifest_bytes: &[u8],
    signature_bytes: &[u8],
    packs_root: &Path,
    verifier: &Verifier,
    downgrade: Downgrade,
) -> Result<PathBuf, Error> {
    let signature = SignatureFile::from_bytes(signature_bytes)?;
    verifier.verify(manifest_bytes, &signature)?;
    let manifest = Manifest::from_bytes(manifest_bytes)?;

    let pinned = manifest
        .download
        .as_ref()
        .ok_or_else(|| Error::Invalid("manifest has no download entry".into()))?;
    let (zst_hash, zst_size) = sha256_file(download)?;
    if zst_size != pinned.size || zst_hash != pinned.sha256 {
        return Err(Error::HashMismatch {
            what: "download",
            expected: pinned.sha256.clone(),
            actual: zst_hash,
        });
    }
    if manifest.database.name != format!("{}.db", manifest.id) {
        return Err(Error::Invalid(format!(
            "database file {:?} must be {}.db",
            manifest.database.name, manifest.id
        )));
    }

    if downgrade == Downgrade::Refuse {
        refuse_downgrade(&manifest, &packs_root.join(&manifest.id))?;
    }

    std::fs::create_dir_all(packs_root).map_err(|e| Error::io(packs_root, e))?;
    let staging = packs_root.join(format!(".{}.installing", manifest.id));
    if staging.exists() {
        std::fs::remove_dir_all(&staging).map_err(|e| Error::io(&staging, e))?;
    }
    std::fs::create_dir(&staging).map_err(|e| Error::io(&staging, e))?;

    let result = stage(
        download,
        &manifest,
        manifest_bytes,
        signature_bytes,
        &staging,
    )
    .and_then(|()| {
        swap(
            &staging,
            &packs_root.join(&manifest.id),
            packs_root,
            &manifest.id,
        )
    });
    if result.is_err() {
        // Best effort: leave no partial directory behind. The original error is what matters.
        let _ = std::fs::remove_dir_all(&staging);
    }
    result
}

/// Errors if `installed_dir` holds a newer version of the same pack than `offered`.
fn refuse_downgrade(offered: &Manifest, installed_dir: &Path) -> Result<(), Error> {
    let Ok(bytes) = std::fs::read(installed_dir.join("manifest.json")) else {
        return Ok(()); // nothing installed (or unreadable): a fresh install
    };
    // The installed manifest was verified when it was installed; an unparsable one is treated as
    // absent so a damaged install can always be repaired.
    let Ok(installed) = Manifest::from_bytes(&bytes) else {
        return Ok(());
    };
    if offered.version_key()? < installed.version_key()? {
        return Err(Error::Downgrade {
            id: offered.id.clone(),
            installed: installed.version,
            offered: offered.version.clone(),
        });
    }
    Ok(())
}

fn stage(
    download: &Path,
    manifest: &Manifest,
    manifest_bytes: &[u8],
    signature_bytes: &[u8],
    staging: &Path,
) -> Result<(), Error> {
    let db_path = staging.join(&manifest.database.name);
    let input = std::fs::File::open(download).map_err(|e| Error::io(download, e))?;
    let mut decoder =
        zstd::stream::read::Decoder::new(input).map_err(|e| Error::io(download, e))?;
    let mut output = std::fs::File::create(&db_path).map_err(|e| Error::io(&db_path, e))?;

    let mut hasher = Sha256::new();
    let mut written = 0u64;
    let mut buf = vec![0u8; 64 * 1024];
    loop {
        let n = decoder.read(&mut buf).map_err(|e| Error::io(download, e))?;
        if n == 0 {
            break;
        }
        written += n as u64;
        if written > manifest.database.size {
            return Err(Error::Invalid(
                "download expands beyond the size in the signed manifest".into(),
            ));
        }
        let chunk = buf.get(..n).unwrap_or_default();
        hasher.update(chunk);
        output
            .write_all(chunk)
            .map_err(|e| Error::io(&db_path, e))?;
    }
    output.sync_all().map_err(|e| Error::io(&db_path, e))?;

    let actual = hex::encode(hasher.finalize());
    if written != manifest.database.size || actual != manifest.database.sha256 {
        return Err(Error::HashMismatch {
            what: "database",
            expected: manifest.database.sha256.clone(),
            actual,
        });
    }
    for (name, bytes) in [
        ("manifest.json", manifest_bytes),
        ("manifest.sig", signature_bytes),
    ] {
        let path = staging.join(name);
        std::fs::write(&path, bytes).map_err(|e| Error::io(&path, e))?;
    }
    Ok(())
}

/// Moves `staging` to `target`, keeping the old version as `.<id>.old` until the new one is in.
fn swap(staging: &Path, target: &Path, root: &Path, id: &str) -> Result<PathBuf, Error> {
    let old = root.join(format!(".{id}.old"));
    if old.exists() {
        std::fs::remove_dir_all(&old).map_err(|e| Error::io(&old, e))?;
    }
    let had_previous = target.exists();
    if had_previous {
        std::fs::rename(target, &old).map_err(|e| Error::io(target, e))?;
    }
    if let Err(e) = std::fs::rename(staging, target) {
        if had_previous {
            // Roll back so the previous version stays usable.
            let _ = std::fs::rename(&old, target);
        }
        return Err(Error::io(target, e));
    }
    if had_previous {
        // Failing to delete the old copy only wastes disk; the install itself succeeded.
        let _ = std::fs::remove_dir_all(&old);
    }
    Ok(target.to_path_buf())
}
