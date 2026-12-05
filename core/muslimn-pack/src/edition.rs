//! Reading an edition pack: a translation or a tafsir, keyed by surah and ayah.

use rusqlite::{OptionalExtension, Row, params};
use serde::{Deserialize, Serialize};

use crate::error::Error;
use crate::manifest::PackKind;
use crate::quran::{SearchOptions, fts_query};
use crate::reader::Pack;

/// One text of an edition: the words about ayat `first_ayah..=last_ayah` of `surah`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Entry {
    /// Surah number.
    pub surah: u16,
    /// First ayah the text covers.
    pub first_ayah: u16,
    /// Last ayah the text covers (equals `first_ayah` for a translation).
    pub last_ayah: u16,
    /// The upstream text, unchanged.
    pub text: String,
    /// Footnotes the edition carries for this entry, if any.
    pub footnotes: Option<String>,
}

/// One edition search result.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct EditionHit {
    /// The matching entry.
    pub entry: Entry,
    /// bm25 relevance; lower is better.
    pub rank: f64,
}

impl Entry {
    /// `(first_ayah, last_ayah)`.
    #[must_use]
    pub fn number_range(&self) -> (u16, u16) {
        (self.first_ayah, self.last_ayah)
    }
}

fn entry_from(row: &Row<'_>) -> rusqlite::Result<Entry> {
    Ok(Entry {
        surah: row.get(0)?,
        first_ayah: row.get(1)?,
        last_ayah: row.get(2)?,
        text: row.get(3)?,
        footnotes: row.get(4)?,
    })
}

const ENTRY_COLUMNS: &str = "surah, first_ayah, last_ayah, text, footnotes";

impl Pack {
    fn require_edition(&self) -> Result<(), Error> {
        match self.manifest().kind {
            PackKind::Translation | PackKind::Tafsir => Ok(()),
            other => Err(Error::Invalid(format!(
                "pack {:?} is a {other:?} pack, not an edition",
                self.manifest().id
            ))),
        }
    }

    /// The text that covers ayah `number` of `surah`, if the edition has one.
    ///
    /// # Errors
    ///
    /// [`Error::Invalid`] if this is not an edition pack, [`Error::Sqlite`] on database errors.
    pub fn edition_entry(&self, surah: u16, number: u16) -> Result<Option<Entry>, Error> {
        self.require_edition()?;
        let mut stmt = self.conn().prepare_cached(&format!(
            "SELECT {ENTRY_COLUMNS} FROM entry
             WHERE surah = ?1 AND first_ayah <= ?2 AND last_ayah >= ?2
             ORDER BY first_ayah DESC LIMIT 1"
        ))?;
        Ok(stmt
            .query_row(params![surah, number], entry_from)
            .optional()?)
    }

    /// Every entry of `surah`, in reading order.
    ///
    /// # Errors
    ///
    /// As [`Pack::edition_entry`].
    pub fn edition_surah(&self, surah: u16) -> Result<Vec<Entry>, Error> {
        self.require_edition()?;
        let mut stmt = self.conn().prepare_cached(&format!(
            "SELECT {ENTRY_COLUMNS} FROM entry WHERE surah = ?1 ORDER BY first_ayah"
        ))?;
        let rows = stmt.query_map([surah], entry_from)?;
        Ok(rows.collect::<Result<Vec<_>, _>>()?)
    }

    /// Full-text search over the edition. Best matches first; an empty query returns nothing.
    ///
    /// # Errors
    ///
    /// As [`Pack::edition_entry`].
    pub fn search_edition(
        &self,
        query: &str,
        options: &SearchOptions,
    ) -> Result<Vec<EditionHit>, Error> {
        self.require_edition()?;
        let Some(expression) = fts_query(query, options) else {
            return Ok(Vec::new());
        };
        let limit = i64::try_from(options.limit.clamp(1, 200)).unwrap_or(20);
        let mut stmt = self.conn().prepare_cached(
            "SELECT e.surah, e.first_ayah, e.last_ayah, e.text, e.footnotes, bm25(entry_fts) AS rank
             FROM entry_fts JOIN entry e ON e.id = entry_fts.rowid
             WHERE entry_fts MATCH ?1
             ORDER BY rank, e.id
             LIMIT ?2",
        )?;
        let hits = stmt.query_map(params![expression, limit], |row| {
            Ok(EditionHit {
                entry: entry_from(row)?,
                rank: row.get(5)?,
            })
        })?;
        Ok(hits.collect::<Result<Vec<_>, _>>()?)
    }
}
