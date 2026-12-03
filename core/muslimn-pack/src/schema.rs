//! SQLite schema of the Quran (`base`) pack.
//!
//! Version 1. Changing a table means bumping [`SCHEMA_VERSION`] and teaching the reader both.

/// `PRAGMA application_id`: ASCII `MUSLIMN`.
pub const APPLICATION_ID: i32 = 0x4445_454E;

/// `PRAGMA user_version` written by this crate and the only one it reads.
pub const SCHEMA_VERSION: u32 = 1;

/// Fixed page size: keeps database bytes reproducible and mmap-friendly.
pub const PAGE_SIZE: u32 = 4096;

/// DDL for the base pack. `ayah.text` is the upstream text byte for byte; `ayah_fts` indexes the
/// normalized form produced by `muslimn_core::text::normalize_arabic` and holds no text of its own.
pub const BASE_SCHEMA_SQL: &str = "
CREATE TABLE meta (
  key   TEXT PRIMARY KEY,
  value TEXT NOT NULL
) WITHOUT ROWID;

CREATE TABLE surah (
  id                INTEGER PRIMARY KEY CHECK (id BETWEEN 1 AND 114),
  name_ar           TEXT    NOT NULL,
  name_translit     TEXT    NOT NULL,
  name_meaning      TEXT    NOT NULL,
  place             TEXT    NOT NULL CHECK (place IN ('meccan', 'medinan')),
  revelation_order  INTEGER NOT NULL CHECK (revelation_order BETWEEN 1 AND 114),
  ayah_count        INTEGER NOT NULL CHECK (ayah_count > 0)
);

CREATE TABLE ayah (
  surah         INTEGER NOT NULL REFERENCES surah (id),
  number        INTEGER NOT NULL CHECK (number > 0),
  ordinal       INTEGER NOT NULL UNIQUE CHECK (ordinal BETWEEN 1 AND 6236),
  juz           INTEGER NOT NULL CHECK (juz BETWEEN 1 AND 30),
  hizb_quarter  INTEGER NOT NULL CHECK (hizb_quarter BETWEEN 1 AND 240),
  page          INTEGER NOT NULL CHECK (page BETWEEN 1 AND 604),
  sajdah        TEXT             CHECK (sajdah IN ('recommended', 'obligatory')),
  text          TEXT    NOT NULL,
  text_norm     TEXT    NOT NULL,
  PRIMARY KEY (surah, number)
) WITHOUT ROWID;

CREATE INDEX ayah_page ON ayah (page, ordinal);
CREATE INDEX ayah_juz  ON ayah (juz, ordinal);

CREATE VIRTUAL TABLE ayah_fts USING fts5 (
  text_norm,
  content = 'ayah',
  content_rowid = 'ordinal',
  tokenize = 'unicode61 remove_diacritics 2'
);
";

/// DDL for an edition pack (a translation or a tafsir): text keyed by the ayat it explains. A
/// translation has one entry per ayah (`first_ayah = last_ayah`); a classical tafsir groups ayat, so
/// an entry covers `first_ayah..=last_ayah`. `text` is the upstream text byte for byte; `entry_fts`
/// indexes the normalized form and holds no text of its own.
pub const EDITION_SCHEMA_SQL: &str = "
CREATE TABLE meta (
  key   TEXT PRIMARY KEY,
  value TEXT NOT NULL
) WITHOUT ROWID;

CREATE TABLE entry (
  id          INTEGER PRIMARY KEY,
  surah       INTEGER NOT NULL CHECK (surah BETWEEN 1 AND 114),
  first_ayah  INTEGER NOT NULL CHECK (first_ayah > 0),
  last_ayah   INTEGER NOT NULL CHECK (last_ayah >= first_ayah),
  text        TEXT    NOT NULL,
  footnotes   TEXT,
  text_norm   TEXT    NOT NULL
);

CREATE UNIQUE INDEX entry_start ON entry (surah, first_ayah);

CREATE VIRTUAL TABLE entry_fts USING fts5 (
  text_norm,
  content = 'entry',
  content_rowid = 'id',
  tokenize = 'unicode61 remove_diacritics 2'
);
";
