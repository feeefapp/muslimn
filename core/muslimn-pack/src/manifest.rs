//! `manifest.json`: the signed description of a pack.

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

use crate::error::Error;

/// Manifest format version understood by this crate.
pub const MANIFEST_FORMAT: u32 = 1;

/// What a pack contains.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
#[non_exhaustive]
pub enum PackKind {
    /// Quran text and indexes, shipped inside the app.
    Base,
    /// One hadith collection.
    Hadith,
    /// One tafsir.
    Tafsir,
    /// One translation.
    Translation,
    /// Mosques of one country.
    Mosques,
    /// Adhkar and duas: sections of short supplications with counts and sources.
    Adhkar,
    /// Offline map of one country: main roads, coastline and place names.
    Map,
    /// Tajweed rule annotations (character ranges) over the base pack's Quran text.
    Tajweed,
}

/// A file a manifest pins by size and sha256.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct FileInfo {
    /// File name, relative to the manifest.
    pub name: String,
    /// Size in bytes.
    pub size: u64,
    /// Lowercase hex sha256.
    pub sha256: String,
}

/// A dataset that went into the pack, copied from `data/sources.json` at build time so the pack
/// carries its own attribution.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct SourceRef {
    /// Dataset id in `sources.json`.
    pub id: String,
    /// Human name.
    pub name: String,
    /// SPDX id or `LicenseRef-…`.
    pub license: String,
    /// The credit line the upstream requires.
    pub attribution: Option<String>,
    /// sha256 of the raw upstream bytes that were packed.
    pub sha256: Option<String>,
}

/// The manifest. Field and map order are fixed so serialization is byte-stable.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Manifest {
    /// Manifest format, [`MANIFEST_FORMAT`].
    pub format: u32,
    /// Pack id, also the database file stem (`base`, `hadith-bukhari`, ...).
    pub id: String,
    /// What the pack holds.
    pub kind: PackKind,
    /// Content version, `YYYY.MM.N`: bump when content changes.
    pub version: String,
    /// Database schema version; the reader refuses versions it does not know.
    pub schema: u32,
    /// BCP 47 language of the content, if it has one.
    pub language: Option<String>,
    /// The SQLite file.
    pub database: FileInfo,
    /// The zstd download of the same file, if produced.
    pub download: Option<FileInfo>,
    /// Row counts by name (`surahs`, `ayat`, ...), checked on open.
    pub counts: BTreeMap<String, u64>,
    /// Datasets, licenses and attribution.
    pub sources: Vec<SourceRef>,
}

impl Manifest {
    /// Serializes the manifest exactly as it is signed: pretty JSON, trailing newline.
    ///
    /// # Errors
    ///
    /// [`Error::Json`] if serialization fails (it cannot for this type; kept for honesty).
    pub fn to_bytes(&self) -> Result<Vec<u8>, Error> {
        let mut bytes = serde_json::to_vec_pretty(self).map_err(|source| Error::Json {
            what: "manifest.json",
            source,
        })?;
        bytes.push(b'\n');
        Ok(bytes)
    }

    /// Parses manifest bytes and checks the format version.
    ///
    /// # Errors
    ///
    /// [`Error::Json`] for malformed JSON, [`Error::Invalid`] for an unknown format or id.
    pub fn from_bytes(bytes: &[u8]) -> Result<Self, Error> {
        let manifest: Manifest = serde_json::from_slice(bytes).map_err(|source| Error::Json {
            what: "manifest.json",
            source,
        })?;
        if manifest.format != MANIFEST_FORMAT {
            return Err(Error::Invalid(format!(
                "manifest format {} is not supported",
                manifest.format
            )));
        }
        let id_ok = !manifest.id.is_empty()
            && manifest
                .id
                .bytes()
                .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-');
        if !id_ok {
            return Err(Error::Invalid(format!(
                "pack id {:?} must be kebab-case ascii",
                manifest.id
            )));
        }
        manifest.version_key()?;
        Ok(manifest)
    }

    /// The content version as numbers `(year, month, n)`, for ordering.
    ///
    /// # Errors
    ///
    /// [`Error::Invalid`] unless the version is exactly three dot-separated numbers (`YYYY.MM.N`).
    pub fn version_key(&self) -> Result<(u32, u32, u32), Error> {
        let bad = || {
            Error::Invalid(format!(
                "pack version {:?} must look like YYYY.MM.N",
                self.version
            ))
        };
        let mut parts = self.version.split('.').map(|p| {
            if p.is_empty() || !p.bytes().all(|b| b.is_ascii_digit()) {
                None
            } else {
                p.parse::<u32>().ok()
            }
        });
        let key = (
            parts.next().flatten(),
            parts.next().flatten(),
            parts.next().flatten(),
        );
        match (key, parts.next()) {
            ((Some(y), Some(m), Some(n)), None) => Ok((y, m, n)),
            _ => Err(bad()),
        }
    }
}
