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

use crate::adhkar::AdhkarSet;
use crate::edition::Entry;
use crate::error::Error;
use crate::hadith::Hadith;
use crate::manifest::{FileInfo, MANIFEST_FORMAT, Manifest, PackKind, SourceRef};
use crate::map::{MapFeature, encode_points, map_cell};
use crate::mosque::{Mosque, cell};
use crate::quran::{Ayah, Place, Surah};
use crate::schema::{
    ADHKAR_SCHEMA_SQL, APPLICATION_ID, BASE_SCHEMA_SQL, EDITION_SCHEMA_SQL, HADITH_SCHEMA_SQL,
    MAP_SCHEMA_SQL, MOSQUES_SCHEMA_SQL, PAGE_SIZE, SCHEMA_VERSION, TAJWEED_SCHEMA_SQL,
};
use crate::tajweed::TajweedSet;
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
    for stale in [db_path.clone(), out_dir.join(format!("{}.db.zst", spec.id))] {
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

/// Writes a hadith pack (one collection): `out_dir/{id}.db`, `.db.zst`, `manifest.json` and
/// `manifest.sig`. Numbers must be unique; they are stored in order.
///
/// # Errors
///
/// [`Error::Invalid`] for no hadith, a duplicate number or an empty text; [`Error::Io`] and
/// [`Error::Sqlite`] otherwise.
pub fn write_hadith_pack(
    spec: &PackSpec,
    hadiths: &[Hadith],
    out_dir: &Path,
    signer: &SigningKey,
) -> Result<Manifest, Error> {
    if hadiths.is_empty() {
        return Err(Error::Invalid("a hadith pack needs hadith".into()));
    }
    let mut sorted: Vec<&Hadith> = hadiths.iter().collect();
    sorted.sort_by_key(|h| h.number);
    for pair in sorted.windows(2) {
        let [a, b] = pair else { continue };
        if a.number == b.number {
            return Err(Error::Invalid(format!("hadith {} appears twice", a.number)));
        }
    }
    if let Some(empty) = sorted
        .iter()
        .find(|h| h.number == 0 || h.text.trim().is_empty())
    {
        return Err(Error::Invalid(format!(
            "hadith {} has no text or a zero number",
            empty.number
        )));
    }
    std::fs::create_dir_all(out_dir).map_err(|e| Error::io(out_dir, e))?;
    let db_path = out_dir.join(format!("{}.db", spec.id));
    for stale in [db_path.clone(), out_dir.join(format!("{}.db.zst", spec.id))] {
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
    conn.execute_batch(HADITH_SCHEMA_SQL)?;
    let tx = conn.transaction()?;
    {
        let mut insert =
            tx.prepare("INSERT INTO hadith (number, text, text_norm) VALUES (?1, ?2, ?3)")?;
        for h in &sorted {
            insert.execute(params![h.number, h.text, normalize_arabic(&h.text)])?;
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
    tx.execute("INSERT INTO hadith_fts (hadith_fts) VALUES ('rebuild')", [])?;
    tx.execute(
        "INSERT INTO hadith_fts (hadith_fts) VALUES ('optimize')",
        [],
    )?;
    tx.commit()?;
    conn.execute_batch("VACUUM")?;
    conn.close().map_err(|(_, e)| Error::Sqlite(e))?;

    seal(
        spec,
        PackKind::Hadith,
        BTreeMap::from([("hadith".to_owned(), sorted.len() as u64)]),
        &db_path,
        out_dir,
        signer,
    )
}

/// Writes an adhkar pack: `out_dir/{id}.db`, `.db.zst`, `manifest.json` and `manifest.sig`.
/// `ayat_per_surah` (114 counts) checks every Quran reference.
///
/// # Errors
///
/// [`Error::Invalid`] for an empty set, duplicate ids, an item in an unknown section, an item with
/// both or neither of a Quran reference and a text, or a reference outside the Quran;
/// [`Error::Io`] and [`Error::Sqlite`] otherwise.
pub fn write_adhkar_pack(
    spec: &PackSpec,
    set: &AdhkarSet,
    ayat_per_surah: &[u16],
    out_dir: &Path,
    signer: &SigningKey,
) -> Result<Manifest, Error> {
    use std::collections::BTreeSet;
    if set.sections.is_empty() || set.items.is_empty() {
        return Err(Error::Invalid(
            "an adhkar pack needs sections and items".into(),
        ));
    }
    let mut sections = BTreeSet::new();
    for s in &set.sections {
        if !sections.insert(s.id.as_str()) {
            return Err(Error::Invalid(format!("section {:?} appears twice", s.id)));
        }
    }
    let mut ids = BTreeSet::new();
    for i in &set.items {
        if !ids.insert(i.id.as_str()) {
            return Err(Error::Invalid(format!("item {:?} appears twice", i.id)));
        }
        if !sections.contains(i.section.as_str()) {
            return Err(Error::Invalid(format!(
                "item {:?} is in unknown section {:?}",
                i.id, i.section
            )));
        }
        if i.quran.is_some() == i.text.is_some() || i.count == 0 {
            return Err(Error::Invalid(format!(
                "item {:?} needs a count and exactly one of a Quran reference and a text",
                i.id
            )));
        }
        if let Some([surah, from, to]) = i.quran {
            let max = usize::from(surah)
                .checked_sub(1)
                .and_then(|k| ayat_per_surah.get(k))
                .copied()
                .unwrap_or(0);
            if from == 0 || from > to || to > max {
                return Err(Error::Invalid(format!(
                    "item {:?}: {surah}:{from}-{to} is outside the Quran",
                    i.id
                )));
            }
        }
        if i.text.as_deref().is_some_and(|t| t.trim().is_empty()) {
            return Err(Error::Invalid(format!("item {:?} has an empty text", i.id)));
        }
    }
    std::fs::create_dir_all(out_dir).map_err(|e| Error::io(out_dir, e))?;
    let db_path = out_dir.join(format!("{}.db", spec.id));
    for stale in [db_path.clone(), out_dir.join(format!("{}.db.zst", spec.id))] {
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
    conn.execute_batch(ADHKAR_SCHEMA_SQL)?;
    let tx = conn.transaction()?;
    {
        let mut section = tx.prepare(
            "INSERT INTO section (id, ord, title_ar, title_en, title_fr) VALUES (?1, ?2, ?3, ?4, ?5)",
        )?;
        for (ord, s) in set.sections.iter().enumerate() {
            section.execute(params![
                s.id, ord as i64, s.title.ar, s.title.en, s.title.fr
            ])?;
        }
        let mut item = tx.prepare(
            "INSERT INTO item (id, section, ord, count, title_ar, title_en, title_fr, note_ar, note_en,
                note_fr, quran_surah, quran_from, quran_to, text, source_pack, source_number)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14, ?15, ?16)",
        )?;
        for i in &set.items {
            item.execute(params![
                i.id,
                i.section,
                i.order,
                i.count,
                i.title.ar,
                i.title.en,
                i.title.fr,
                i.note.as_ref().map(|n| &n.ar),
                i.note.as_ref().map(|n| &n.en),
                i.note.as_ref().map(|n| &n.fr),
                i.quran.map(|q| q[0]),
                i.quran.map(|q| q[1]),
                i.quran.map(|q| q[2]),
                i.text,
                i.source.as_ref().map(|s| &s.pack),
                i.source.as_ref().map(|s| s.number),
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
    tx.commit()?;
    conn.execute_batch("VACUUM")?;
    conn.close().map_err(|(_, e)| Error::Sqlite(e))?;

    seal(
        spec,
        PackKind::Adhkar,
        BTreeMap::from([
            ("sections".to_owned(), set.sections.len() as u64),
            ("items".to_owned(), set.items.len() as u64),
        ]),
        &db_path,
        out_dir,
        signer,
    )
}

/// Writes a mosques pack: `out_dir/{id}.db`, `.db.zst`, `manifest.json` and `manifest.sig`.
///
/// # Errors
///
/// [`Error::Invalid`] for no mosques or a coordinate out of range; [`Error::Io`] and
/// [`Error::Sqlite`] otherwise.
pub fn write_mosques_pack(
    spec: &PackSpec,
    mosques: &[Mosque],
    out_dir: &Path,
    signer: &SigningKey,
) -> Result<Manifest, Error> {
    if mosques.is_empty() {
        return Err(Error::Invalid("a mosques pack needs mosques".into()));
    }
    if let Some(bad) = mosques
        .iter()
        .find(|m| !(-90.0..=90.0).contains(&m.lat) || !(-180.0..=180.0).contains(&m.lon))
    {
        return Err(Error::Invalid(format!(
            "{} has coordinates out of range",
            bad.osm
        )));
    }
    std::fs::create_dir_all(out_dir).map_err(|e| Error::io(out_dir, e))?;
    let db_path = out_dir.join(format!("{}.db", spec.id));
    for stale in [db_path.clone(), out_dir.join(format!("{}.db.zst", spec.id))] {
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
    conn.execute_batch(MOSQUES_SCHEMA_SQL)?;
    let tx = conn.transaction()?;
    {
        let mut insert = tx.prepare(
            "INSERT INTO mosque (osm, lat, lon, cell_lat, cell_lon, name, name_ar, name_fr, name_en)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9)",
        )?;
        for m in mosques {
            insert.execute(params![
                m.osm,
                m.lat,
                m.lon,
                cell(m.lat),
                cell(m.lon),
                m.name,
                m.name_ar,
                m.name_fr,
                m.name_en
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
    tx.commit()?;
    conn.execute_batch("VACUUM")?;
    conn.close().map_err(|(_, e)| Error::Sqlite(e))?;

    seal(
        spec,
        PackKind::Mosques,
        BTreeMap::from([("mosques".to_owned(), mosques.len() as u64)]),
        &db_path,
        out_dir,
        signer,
    )
}

/// Writes a map pack: `out_dir/{id}.db`, `.db.zst`, `manifest.json` and `manifest.sig`.
///
/// # Errors
///
/// [`Error::Invalid`] for no features, an empty polyline or a coordinate out of range;
/// [`Error::Io`] and [`Error::Sqlite`] otherwise.
pub fn write_map_pack(
    spec: &PackSpec,
    features: &[MapFeature],
    out_dir: &Path,
    signer: &SigningKey,
) -> Result<Manifest, Error> {
    if features.is_empty() {
        return Err(Error::Invalid("a map pack needs features".into()));
    }
    for f in features {
        if f.points.is_empty()
            || f.points
                .iter()
                .any(|[lat, lon]| !(-90.0..=90.0).contains(lat) || !(-180.0..=180.0).contains(lon))
        {
            return Err(Error::Invalid(
                "a map feature has no points or bad coordinates".into(),
            ));
        }
    }
    std::fs::create_dir_all(out_dir).map_err(|e| Error::io(out_dir, e))?;
    let db_path = out_dir.join(format!("{}.db", spec.id));
    for stale in [db_path.clone(), out_dir.join(format!("{}.db.zst", spec.id))] {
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
    conn.execute_batch(MAP_SCHEMA_SQL)?;
    let tx = conn.transaction()?;
    {
        let mut insert = tx.prepare(
            "INSERT INTO feature (layer, class, min_lat, max_lat, min_lon, max_lon, name, name_ar, name_fr, geom)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10)",
        )?;
        let mut cell_row = tx.prepare(
            "INSERT OR IGNORE INTO feature_cell (cell_lat, cell_lon, feature_id) VALUES (?1, ?2, ?3)",
        )?;
        for f in features {
            let fold = |pick: fn(&[f64; 2]) -> f64, min: bool| {
                f.points.iter().map(pick).fold(
                    if min {
                        f64::INFINITY
                    } else {
                        f64::NEG_INFINITY
                    },
                    |a, b| if min { a.min(b) } else { a.max(b) },
                )
            };
            let (min_lat, max_lat) = (fold(|p| p[0], true), fold(|p| p[0], false));
            let (min_lon, max_lon) = (fold(|p| p[1], true), fold(|p| p[1], false));
            insert.execute(params![
                f.layer,
                f.class,
                min_lat,
                max_lat,
                min_lon,
                max_lon,
                f.name,
                f.name_ar,
                f.name_fr,
                encode_points(&f.points)
            ])?;
            let id = tx.last_insert_rowid();
            for a in map_cell(min_lat)..=map_cell(max_lat) {
                for b in map_cell(min_lon)..=map_cell(max_lon) {
                    cell_row.execute(params![a, b, id])?;
                }
            }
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
    tx.commit()?;
    conn.execute_batch("VACUUM")?;
    conn.close().map_err(|(_, e)| Error::Sqlite(e))?;

    seal(
        spec,
        PackKind::Map,
        BTreeMap::from([("features".to_owned(), features.len() as u64)]),
        &db_path,
        out_dir,
        signer,
    )
}

/// Writes a tajweed pack: `out_dir/{id}.db`, `.db.zst`, `manifest.json` and `manifest.sig`.
/// `text_sha256` names the ayah text the ranges were made for (kept in the pack's meta).
///
/// # Errors
///
/// [`Error::Invalid`] for no rules or marks, a mark with an unknown rule, an empty range or a
/// bad `"surah:ayah"` key; [`Error::Io`] and [`Error::Sqlite`] otherwise.
pub fn write_tajweed_pack(
    spec: &PackSpec,
    set: &TajweedSet,
    text_sha256: &str,
    out_dir: &Path,
    signer: &SigningKey,
) -> Result<Manifest, Error> {
    let total: usize = set.ayat.values().map(Vec::len).sum();
    if set.rules.is_empty() || total == 0 {
        return Err(Error::Invalid(
            "a tajweed pack needs rules and marks".into(),
        ));
    }
    let mut parsed: Vec<(u16, u16, [u32; 3])> = Vec::with_capacity(total);
    for (key, marks) in &set.ayat {
        let (s, a) = key
            .split_once(':')
            .and_then(|(s, a)| Some((s.parse::<u16>().ok()?, a.parse::<u16>().ok()?)))
            .filter(|(s, a)| (1..=114).contains(s) && *a >= 1)
            .ok_or_else(|| Error::Invalid(format!("bad ayah key {key:?}")))?;
        for m in marks {
            if usize::try_from(m[0]).map_or(true, |i| i >= set.rules.len()) || m[2] <= m[1] {
                return Err(Error::Invalid(format!("bad tajweed mark {m:?} in {key}")));
            }
            parsed.push((s, a, *m));
        }
    }
    std::fs::create_dir_all(out_dir).map_err(|e| Error::io(out_dir, e))?;
    let db_path = out_dir.join(format!("{}.db", spec.id));
    for stale in [db_path.clone(), out_dir.join(format!("{}.db.zst", spec.id))] {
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
    conn.execute_batch(TAJWEED_SCHEMA_SQL)?;
    let tx = conn.transaction()?;
    {
        let mut rule = tx.prepare("INSERT INTO rule (id, name) VALUES (?1, ?2)")?;
        for (i, name) in set.rules.iter().enumerate() {
            rule.execute(params![i as i64, name])?;
        }
        let mut mark = tx.prepare(
            "INSERT OR IGNORE INTO mark (surah, ayah, start, end, rule) VALUES (?1, ?2, ?3, ?4, ?5)",
        )?;
        for (s, a, m) in &parsed {
            mark.execute(params![s, a, m[1], m[2], m[0]])?;
        }
    }
    {
        let mut meta = tx.prepare("INSERT INTO meta (key, value) VALUES (?1, ?2)")?;
        for (k, v) in [
            ("pack_id", spec.id.as_str()),
            ("pack_version", spec.version.as_str()),
            ("text_sha256", text_sha256),
        ] {
            meta.execute([k, v])?;
        }
        for (k, v) in &spec.extra_meta {
            if matches!(k.as_str(), "pack_id" | "pack_version" | "text_sha256") {
                return Err(Error::Invalid(format!("extra meta key {k:?} is reserved")));
            }
            meta.execute([k.as_str(), v.as_str()])?;
        }
    }
    tx.commit()?;
    conn.execute_batch("VACUUM")?;
    conn.close().map_err(|(_, e)| Error::Sqlite(e))?;

    seal(
        spec,
        PackKind::Tajweed,
        BTreeMap::from([
            ("rules".to_owned(), set.rules.len() as u64),
            ("marks".to_owned(), total as u64),
        ]),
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
