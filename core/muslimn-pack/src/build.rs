//! Writing packs. Used by `muslimn-packer` and by tests; the app never links this module.
//!
//! Builds are reproducible: fixed page size, rows inserted in key order, `VACUUM`ed, no
//! timestamps. The same inputs and the same SQLite and zstd versions (pinned by `Cargo.lock`)
//! give byte-identical files, so anyone can rebuild a pack and compare hashes.

use std::collections::BTreeMap;
use std::path::Path;

use ed25519_dalek::{Signer, SigningKey};
use muslimn_core::text::normalize_arabic;
use rusqlite::{Connection, params};

use crate::error::Error;
use crate::manifest::{FileInfo, MANIFEST_FORMAT, Manifest, PackKind, SourceRef};
use crate::quran::{Ayah, Place, Surah};
use crate::edition::Entry;
use crate::schema::{
    APPLICATION_ID, BASE_SCHEMA_SQL, EDITION_SCHEMA_SQL, PAGE_SIZE, SCHEMA_VERSION,
};
use crate::verify::{SignatureFile, key_id, sha256_file};

/// What identifies a pack being built.
#[derive(Debug, Clone)]
pub struct PackSpec {
    /// Pack id (kebab-case ascii); also names the files.
    pub id: String,
    /// Content version, `YYYY.MM.N`.
    pub version: String,
    /// BCP 47 language of the text.
    pub language: Option<String>,
    /// Datasets that went in, for attribution.
    pub sources: Vec<SourceRef>,
    /// Extra `meta` rows (license notices, the basmala): key to value. Keys must not collide with
    /// the built-in `pack_id`, `pack_version` and `text_edition`.
    pub extra_meta: BTreeMap<String, String>,
}

/// zstd level for the download file. High: it is compressed once and downloaded many times.
const ZSTD_LEVEL: i32 = 19;

/// Generates a fresh signing key from the operating system's random source.
///
/// # Errors
///
/// [`Error::Invalid`] if the OS random source fails.
pub fn generate_signing_key() -> Result<SigningKey, Error> {
    let mut seed = [0u8; 32];
    getrandom::fill(&mut seed).map_err(|e| Error::Invalid(format!("random source: {e}")))?;
    Ok(SigningKey::from_bytes(&seed))
}

/// A **public, insecure** signing key for development and CI: anyone can sign with it, so a pack
/// signed by it proves nothing. Debug builds of the app may trust it; release builds never do.
#[must_use]
pub fn dev_signing_key() -> SigningKey {
    use sha2::{Digest, Sha256};
    let seed: [u8; 32] =
        Sha256::digest(b"deen-dev-signing-key: public, insecure, development only").into();
    SigningKey::from_bytes(&seed)
}

/// Parses a signing key from 64 hex characters (the 32-byte seed).
///
/// # Errors
///
/// [`Error::MalformedSignature`] if `hex_seed` is not 64 hex characters.
pub fn signing_key_from_hex(hex_seed: &str) -> Result<SigningKey, Error> {
    let seed: [u8; 32] = hex::decode(hex_seed.trim())
        .ok()
        .and_then(|v| v.try_into().ok())
        .ok_or_else(|| Error::MalformedSignature("signing key must be 64 hex characters".into()))?;
    Ok(SigningKey::from_bytes(&seed))
}

/// Writes `out_dir/{id}.db`, `{id}.db.zst`, `manifest.json` and `manifest.sig` for a Quran
/// (`base`) pack and returns the manifest.
///
/// Inputs must already be validated (the packer's integrity checks run first); the schema's
/// `CHECK` constraints are a second line of defence.
///
/// # Errors
///
/// [`Error::Io`], [`Error::Sqlite`] or [`Error::Invalid`] (non-kebab-case id, empty input).
pub fn write_base_pack(
    spec: &PackSpec,
    surahs: &[Surah],
    ayat: &[Ayah],
    out_dir: &Path,
    signer: &SigningKey,
) -> Result<Manifest, Error> {
    if surahs.is_empty() || ayat.is_empty() {
        return Err(Error::Invalid("a base pack needs surahs and ayat".into()));
    }
    std::fs::create_dir_all(out_dir).map_err(|e| Error::io(out_dir, e))?;
    let db_name = format!("{}.db", spec.id);
    let db_path = out_dir.join(&db_name);
    for stale in [db_path.clone(), out_dir.join(format!("{db_name}.zst"))] {
        match std::fs::remove_file(&stale) {
            Ok(()) => {}
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => {}
            Err(e) => return Err(Error::io(&stale, e)),
        }
    }

    write_database(spec, surahs, ayat, &db_path)?;

    seal(
        spec,
        PackKind::Base,
        BTreeMap::from([
            ("surahs".to_owned(), surahs.len() as u64),
            ("ayat".to_owned(), ayat.len() as u64),
        ]),
        &db_path,
        out_dir,
        signer,
    )
}

/// Hashes and compresses the finished database, then writes and signs the manifest.
fn seal(
    spec: &PackSpec,
    kind: PackKind,
    counts: BTreeMap<String, u64>,
    db_path: &Path,
    out_dir: &Path,
    signer: &SigningKey,
) -> Result<Manifest, Error> {
    let db_name = db_path
        .file_name()
        .map(|n| n.to_string_lossy().into_owned())
        .unwrap_or_default();
    let (sha256, size) = sha256_file(db_path)?;
    let download = compress(db_path, &out_dir.join(format!("{db_name}.zst")))?;
    let manifest = Manifest {
        format: MANIFEST_FORMAT,
        id: spec.id.clone(),
        kind,
        version: spec.version.clone(),
        schema: SCHEMA_VERSION,
        language: spec.language.clone(),
        database: FileInfo {
            name: db_name,
            size,
            sha256,
        },
        download: Some(download),
        counts,
        sources: spec.sources.clone(),
    };
    // Re-parse our own bytes so an invalid id is rejected here, not on a user's phone.
    let manifest_bytes = manifest.to_bytes()?;
    Manifest::from_bytes(&manifest_bytes)?;
    let signature = SignatureFile {
        alg: "ed25519".into(),
        key_id: key_id(&signer.verifying_key()),
        signature: hex::encode(signer.sign(&manifest_bytes).to_bytes()),
    };
    write_file(&out_dir.join("manifest.json"), &manifest_bytes)?;
    write_file(&out_dir.join("manifest.sig"), &signature.to_bytes()?)?;
    Ok(manifest)
}

/// Writes an edition pack (a translation or a tafsir): `out_dir/{id}.db`, `.db.zst`, `manifest.json`
/// and `manifest.sig`. Entries must not overlap; they are stored in reading order.
///
/// # Errors
///
/// [`Error::Invalid`] for a kind that is not `Translation` or `Tafsir`, no entries, an empty text
/// or overlapping entries; [`Error::Io`] and [`Error::Sqlite`] otherwise.
pub fn write_edition_pack(
    spec: &PackSpec,
    kind: PackKind,
    entries: &[Entry],
    out_dir: &Path,
    signer: &SigningKey,
) -> Result<Manifest, Error> {
    if !matches!(kind, PackKind::Translation | PackKind::Tafsir) {
        return Err(Error::Invalid(format!("{kind:?} is not an edition kind")));
    }
    if entries.is_empty() {
        return Err(Error::Invalid("an edition pack needs entries".into()));
    }
    let mut sorted: Vec<&Entry> = entries.iter().collect();
    sorted.sort_by_key(|e| (e.surah, e.first_ayah));
    for pair in sorted.windows(2) {
        let [a, b] = pair else { continue };
        if a.surah == b.surah && a.last_ayah >= b.first_ayah {
            return Err(Error::Invalid(format!(
                "entries {}:{}-{} and {}:{}-{} overlap",
                a.surah, a.first_ayah, a.last_ayah, b.surah, b.first_ayah, b.last_ayah
            )));
        }
    }
    if let Some(empty) = sorted.iter().find(|e| e.text.trim().is_empty()) {
        return Err(Error::Invalid(format!(
            "entry {}:{} has no text",
            empty.surah, empty.first_ayah
        )));
    }
    std::fs::create_dir_all(out_dir).map_err(|e| Error::io(out_dir, e))?;
    let db_path = out_dir.join(format!("{}.db", spec.id));
    for stale in [
        db_path.clone(),
        out_dir.join(format!("{}.db.zst", spec.id)),
    ] {
        match std::fs::remove_file(&stale) {
            Ok(()) => {}
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => {}
            Err(e) => return Err(Error::io(&stale, e)),
        }
    }

    let mut conn = Connection::open(&db_path)?;
    conn.pragma_update(None, "page_size", PAGE_SIZE)?;
    conn.pragma_update(None, "journal_mode", "OFF")?;
    conn.pragma_update(None, "synchronous", "OFF")?;
    conn.pragma_update(None, "application_id", APPLICATION_ID)?;
    conn.pragma_update(None, "user_version", SCHEMA_VERSION)?;
    conn.execute_batch(EDITION_SCHEMA_SQL)?;
    let tx = conn.transaction()?;
    {
        let mut insert = tx.prepare(
            "INSERT INTO entry (surah, first_ayah, last_ayah, text, footnotes, text_norm)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6)",
        )?;
        for e in &sorted {
            insert.execute(params![
                e.surah,
                e.first_ayah,
                e.last_ayah,
                e.text,
                e.footnotes,
                normalize_arabic(&e.text)
            ])?;
        }
    }
    {
        let mut meta = tx.prepare("INSERT INTO meta (key, value) VALUES (?1, ?2)")?;
        for (k, v) in [
            ("pack_id", spec.id.as_str()),
            ("pack_version", spec.version.as_str()),
        ] {
            meta.execute([k, v])?;
        }
        for (k, v) in &spec.extra_meta {
            if matches!(k.as_str(), "pack_id" | "pack_version") {
                return Err(Error::Invalid(format!("extra meta key {k:?} is reserved")));
            }
            meta.execute([k.as_str(), v.as_str()])?;
        }
    }
    tx.execute("INSERT INTO entry_fts (entry_fts) VALUES ('rebuild')", [])?;
    tx.execute("INSERT INTO entry_fts (entry_fts) VALUES ('optimize')", [])?;
    tx.commit()?;
    conn.execute_batch("VACUUM")?;
    conn.close().map_err(|(_, e)| Error::Sqlite(e))?;

    seal(
        spec,
        kind,
        BTreeMap::from([("entries".to_owned(), sorted.len() as u64)]),
        &db_path,
        out_dir,
        signer,
    )
}

fn write_file(path: &Path, bytes: &[u8]) -> Result<(), Error> {
    std::fs::write(path, bytes).map_err(|e| Error::io(path, e))
}

fn write_database(
    spec: &PackSpec,
    surahs: &[Surah],
    ayat: &[Ayah],
    path: &Path,
) -> Result<(), Error> {
    let mut conn = Connection::open(path)?;
    // Pragmas that fix the file layout must come before the first table.
    conn.pragma_update(None, "page_size", PAGE_SIZE)?;
    conn.pragma_update(None, "journal_mode", "OFF")?;
    conn.pragma_update(None, "synchronous", "OFF")?;
    conn.pragma_update(None, "application_id", APPLICATION_ID)?;
    conn.pragma_update(None, "user_version", SCHEMA_VERSION)?;
    conn.execute_batch(BASE_SCHEMA_SQL)?;

    let tx = conn.transaction()?;
    {
        let mut insert = tx.prepare(
            "INSERT INTO surah (id, name_ar, name_translit, name_meaning, place, revelation_order, ayah_count)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7)",
        )?;
        let mut sorted: Vec<&Surah> = surahs.iter().collect();
        sorted.sort_by_key(|s| s.id);
        for s in sorted {
            let place = match s.place {
                Place::Meccan => "meccan",
                Place::Medinan => "medinan",
            };
            insert.execute(params![
                s.id,
                s.name_ar,
                s.name_translit,
                s.name_meaning,
                place,
                s.revelation_order,
                s.ayah_count
            ])?;
        }
    }
    {
        let mut insert = tx.prepare(
            "INSERT INTO ayah (surah, number, ordinal, juz, hizb_quarter, page, sajdah, text, text_norm)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9)",
        )?;
        let mut sorted: Vec<&Ayah> = ayat.iter().collect();
        sorted.sort_by_key(|a| a.ordinal);
        for a in sorted {
            insert.execute(params![
                a.surah,
                a.number,
                a.ordinal,
                a.juz,
                a.hizb_quarter,
                a.page,
                a.sajdah,
                a.text,
                normalize_arabic(&a.text)
            ])?;
        }
    }
    {
        let mut meta = tx.prepare("INSERT INTO meta (key, value) VALUES (?1, ?2)")?;
        for (k, v) in [
            ("pack_id", spec.id.as_str()),
            ("pack_version", spec.version.as_str()),
            ("text_edition", "uthmani"),
        ] {
            meta.execute([k, v])?;
        }
        for (k, v) in &spec.extra_meta {
            if matches!(k.as_str(), "pack_id" | "pack_version" | "text_edition") {
                return Err(Error::Invalid(format!("extra meta key {k:?} is reserved")));
            }
            meta.execute([k.as_str(), v.as_str()])?;
        }
    }
    tx.execute("INSERT INTO ayah_fts (ayah_fts) VALUES ('rebuild')", [])?;
    tx.execute("INSERT INTO ayah_fts (ayah_fts) VALUES ('optimize')", [])?;
    tx.commit()?;

    conn.execute_batch("VACUUM")?;
    conn.close().map_err(|(_, e)| Error::Sqlite(e))?;
    Ok(())
}

fn compress(db_path: &Path, out_path: &Path) -> Result<FileInfo, Error> {
    let input = std::fs::File::open(db_path).map_err(|e| Error::io(db_path, e))?;
    let output = std::fs::File::create(out_path).map_err(|e| Error::io(out_path, e))?;
    zstd::stream::copy_encode(input, output, ZSTD_LEVEL).map_err(|e| Error::io(out_path, e))?;
    let (sha256, size) = sha256_file(out_path)?;
    let name = out_path
        .file_name()
        .map(|n| n.to_string_lossy().into_owned())
        .unwrap_or_default();
    Ok(FileInfo { name, size, sha256 })
}
