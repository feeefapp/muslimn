//! Opening a pack: verify the chain of trust, then open the database read-only.

use std::path::Path;

use rusqlite::{Connection, OpenFlags};

use crate::error::Error;
use crate::manifest::{Manifest, PackKind};
use crate::schema::{APPLICATION_ID, SCHEMA_VERSION};
use crate::verify::{SignatureFile, Verifier, sha256_file};

/// An open, verified, read-only pack.
///
/// A `Pack` owns one SQLite connection, so it is `Send` but not `Sync`: give each thread (or
/// isolate) its own `Pack`. Opening is cheap; SQLite memory-maps the file.
#[derive(Debug)]
pub struct Pack {
    conn: Connection,
    manifest: Manifest,
}

/// How much of the chain to check when opening.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Check {
    /// Signature, size and the full sha256 of the database.
    Full,
    /// Signature and size only; the hash was verified at install time.
    Quick,
}

impl Pack {
    /// Opens the pack in `dir` after checking the manifest signature against `verifier`, the
    /// database size and its **full sha256**. Use this at install time and in tools.
    ///
    /// # Errors
    ///
    /// [`Error::BadSignature`], [`Error::HashMismatch`], [`Error::Invalid`], [`Error::Io`] or
    /// [`Error::Sqlite`] if any link of the chain fails.
    pub fn open(dir: &Path, verifier: &Verifier) -> Result<Self, Error> {
        Self::open_with(dir, verifier, Check::Full)
    }

    /// Like [`Pack::open`] but skips re-hashing the database (signature and size are still
    /// checked). For app start-up, after the pack was fully verified when it was installed.
    ///
    /// # Errors
    ///
    /// Same as [`Pack::open`], except [`Error::HashMismatch`].
    pub fn open_quick(dir: &Path, verifier: &Verifier) -> Result<Self, Error> {
        Self::open_with(dir, verifier, Check::Quick)
    }

    fn open_with(dir: &Path, verifier: &Verifier, check: Check) -> Result<Self, Error> {
        let read =
            |name: &str| std::fs::read(dir.join(name)).map_err(|e| Error::io(&dir.join(name), e));
        let manifest_bytes = read("manifest.json")?;
        let signature = SignatureFile::from_bytes(&read("manifest.sig")?)?;
        verifier.verify(&manifest_bytes, &signature)?;
        let manifest = Manifest::from_bytes(&manifest_bytes)?;

        let db_name = &manifest.database.name;
        if db_name != &format!("{}.db", manifest.id) {
            return Err(Error::Invalid(format!(
                "database file {db_name:?} must be {}.db",
                manifest.id
            )));
        }
        let db_path = dir.join(db_name);
        let size = std::fs::metadata(&db_path)
            .map_err(|e| Error::io(&db_path, e))?
            .len();
        if size != manifest.database.size {
            return Err(Error::Invalid(format!(
                "{db_name} is {size} bytes, manifest says {}",
                manifest.database.size
            )));
        }
        if check == Check::Full {
            let (actual, _) = sha256_file(&db_path)?;
            if actual != manifest.database.sha256 {
                return Err(Error::HashMismatch {
                    what: "database",
                    expected: manifest.database.sha256.clone(),
                    actual,
                });
            }
        }

        let conn = Connection::open_with_flags(
            &db_path,
            OpenFlags::SQLITE_OPEN_READ_ONLY | OpenFlags::SQLITE_OPEN_NO_MUTEX,
        )?;
        conn.pragma_update(None, "query_only", true)?;
        // Memory-map up to 256 MiB: pages are read straight from the page cache.
        conn.pragma_update(None, "mmap_size", 268_435_456_i64)?;

        let application_id: i32 = conn.pragma_query_value(None, "application_id", |r| r.get(0))?;
        let user_version: u32 = conn.pragma_query_value(None, "user_version", |r| r.get(0))?;
        if application_id != APPLICATION_ID
            || user_version != SCHEMA_VERSION
            || manifest.schema != SCHEMA_VERSION
        {
            return Err(Error::Invalid(format!(
                "unsupported database: application_id {application_id:#x}, schema {user_version} (manifest {}), expected schema {SCHEMA_VERSION}",
                manifest.schema
            )));
        }
        let pack = Self { conn, manifest };
        pack.check_meta()?;
        Ok(pack)
    }

    /// The signed manifest this pack was opened from.
    #[must_use]
    pub fn manifest(&self) -> &Manifest {
        &self.manifest
    }

    pub(crate) fn conn(&self) -> &Connection {
        &self.conn
    }

    /// One value from the pack's `meta` table (`basmala`, `license_notice`, ...), if present.
    ///
    /// # Errors
    ///
    /// [`Error::Sqlite`] on database errors.
    pub fn meta(&self, key: &str) -> Result<Option<String>, Error> {
        let mut stmt = self
            .conn
            .prepare_cached("SELECT value FROM meta WHERE key = ?1")?;
        let mut rows = stmt.query([key])?;
        Ok(rows.next()?.map(|r| r.get(0)).transpose()?)
    }

    /// The database and the signed manifest must describe the same pack.
    fn check_meta(&self) -> Result<(), Error> {
        for (key, expected) in [
            ("pack_id", &self.manifest.id),
            ("pack_version", &self.manifest.version),
        ] {
            let actual = self.meta(key)?;
            if actual.as_deref() != Some(expected.as_str()) {
                return Err(Error::Invalid(format!(
                    "meta.{key} is {actual:?}, manifest says {expected:?}"
                )));
            }
        }
        if self.manifest.kind == PackKind::Base {
            for (name, table) in [("surahs", "surah"), ("ayat", "ayah")] {
                let actual: i64 =
                    self.conn
                        .query_row(&format!("SELECT COUNT(*) FROM {table}"), [], |r| r.get(0))?;
                let expected = self.manifest.counts.get(name).copied();
                if expected != u64::try_from(actual).ok() {
                    return Err(Error::Invalid(format!(
                        "{name}: database has {actual}, manifest says {expected:?}"
                    )));
                }
            }
        }
        if matches!(self.manifest.kind, PackKind::Translation | PackKind::Tafsir) {
            let actual: i64 = self
                .conn
                .query_row("SELECT COUNT(*) FROM entry", [], |r| r.get(0))?;
            let expected = self.manifest.counts.get("entries").copied();
            if expected != u64::try_from(actual).ok() {
                return Err(Error::Invalid(format!(
                    "entries: database has {actual}, manifest says {expected:?}"
                )));
            }
        }
        Ok(())
    }
}
