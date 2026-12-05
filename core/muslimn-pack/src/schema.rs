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

/// DDL for a hadith pack: one collection, numbered in the order of its source. `text` is the
/// upstream Arabic with its vowel marks; `entry_fts` indexes the normalized form and holds no text
/// of its own. No grade column: a hadith without a licensed grade source is explicitly ungraded.
pub const HADITH_SCHEMA_SQL: &str = "
CREATE TABLE meta (
  key   TEXT PRIMARY KEY,
  value TEXT NOT NULL
) WITHOUT ROWID;

CREATE TABLE hadith (
  number    INTEGER PRIMARY KEY CHECK (number > 0),
  text      TEXT    NOT NULL,
  text_norm TEXT    NOT NULL
);

CREATE VIRTUAL TABLE hadith_fts USING fts5 (
  text_norm,
  content = 'hadith',
  content_rowid = 'number',
  tokenize = 'unicode61 remove_diacritics 2'
);
";

/// DDL for an adhkar pack: sections of short supplications. An item is either a Quran reference
/// (the app reads the text from the base pack) or a text cut from a hadith, with that hadith's pack
/// and number. Titles and notes exist in each app language.
pub const ADHKAR_SCHEMA_SQL: &str = "
CREATE TABLE meta (
  key   TEXT PRIMARY KEY,
  value TEXT NOT NULL
) WITHOUT ROWID;

CREATE TABLE section (
  id       TEXT PRIMARY KEY,
  ord      INTEGER NOT NULL,
  title_ar TEXT NOT NULL,
  title_en TEXT NOT NULL,
  title_fr TEXT NOT NULL
) WITHOUT ROWID;

CREATE TABLE item (
  id            TEXT PRIMARY KEY,
  section       TEXT NOT NULL REFERENCES section (id),
  ord           INTEGER NOT NULL,
  count         INTEGER NOT NULL CHECK (count > 0),
  title_ar      TEXT NOT NULL,
  title_en      TEXT NOT NULL,
  title_fr      TEXT NOT NULL,
  note_ar       TEXT,
  note_en       TEXT,
  note_fr       TEXT,
  quran_surah   INTEGER CHECK (quran_surah BETWEEN 1 AND 114),
  quran_from    INTEGER,
  quran_to      INTEGER,
  text          TEXT,
  source_pack   TEXT,
  source_number INTEGER,
  CHECK ((quran_surah IS NOT NULL) <> (text IS NOT NULL))
) WITHOUT ROWID;

CREATE INDEX item_section ON item (section, ord);
";

/// DDL for a mosques pack: points from OpenStreetMap on a 0.1 degree grid (about 11 km), so a
/// nearest query reads a few cells instead of the whole country. Distances are computed by the
/// reader, not stored.
pub const MOSQUES_SCHEMA_SQL: &str = "
CREATE TABLE meta (
  key   TEXT PRIMARY KEY,
  value TEXT NOT NULL
) WITHOUT ROWID;

CREATE TABLE mosque (
  id       INTEGER PRIMARY KEY,
  osm      TEXT    NOT NULL,
  lat      REAL    NOT NULL CHECK (lat BETWEEN -90 AND 90),
  lon      REAL    NOT NULL CHECK (lon BETWEEN -180 AND 180),
  cell_lat INTEGER NOT NULL,
  cell_lon INTEGER NOT NULL,
  name     TEXT,
  name_ar  TEXT,
  name_fr  TEXT,
  name_en  TEXT
);

CREATE INDEX mosque_cell ON mosque (cell_lat, cell_lon);
";

/// Schema of a map pack: main roads, coastline and place names as simplified polylines, indexed by
/// 0.5 degree cells (a feature that crosses cells is listed in each; the reader dedupes).
/// Coordinates are little-endian `i32` pairs (lat, lon) in 1e-5 degrees.
pub const MAP_SCHEMA_SQL: &str = "
CREATE TABLE meta (
  key   TEXT PRIMARY KEY,
  value TEXT NOT NULL
) WITHOUT ROWID;

CREATE TABLE feature (
  id      INTEGER PRIMARY KEY,
  layer   INTEGER NOT NULL,
  class   INTEGER NOT NULL,
  min_lat REAL NOT NULL,
  max_lat REAL NOT NULL,
  min_lon REAL NOT NULL,
  max_lon REAL NOT NULL,
  name    TEXT,
  name_ar TEXT,
  name_fr TEXT,
  geom    BLOB NOT NULL
);

CREATE TABLE feature_cell (
  cell_lat   INTEGER NOT NULL,
  cell_lon   INTEGER NOT NULL,
  feature_id INTEGER NOT NULL,
  PRIMARY KEY (cell_lat, cell_lon, feature_id)
) WITHOUT ROWID;
";

/// Schema of a tajweed pack: rule names, and for each ayah the character ranges (Unicode code
/// points of the base pack's ayah text) that follow a rule. The ranges belong to one specific
/// text: the pack's `text_sha256` meta row says which.
pub const TAJWEED_SCHEMA_SQL: &str = "
CREATE TABLE meta (
  key   TEXT PRIMARY KEY,
  value TEXT NOT NULL
) WITHOUT ROWID;

CREATE TABLE rule (
  id   INTEGER PRIMARY KEY,
  name TEXT NOT NULL UNIQUE
);

CREATE TABLE mark (
  surah INTEGER NOT NULL CHECK (surah BETWEEN 1 AND 114),
  ayah  INTEGER NOT NULL CHECK (ayah >= 1),
  start INTEGER NOT NULL CHECK (start >= 0),
  end   INTEGER NOT NULL CHECK (end > start),
  rule  INTEGER NOT NULL REFERENCES rule (id),
  PRIMARY KEY (surah, ayah, start, end, rule)
) WITHOUT ROWID;
";
