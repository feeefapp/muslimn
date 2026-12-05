//! Reading a hadith pack: one collection, numbered as its source numbers it.

use rusqlite::{Row, params};
use serde::{Deserialize, Serialize};

use crate::error::Error;
use crate::manifest::PackKind;
use crate::quran::{SearchOptions, fts_query};
use crate::reader::Pack;

/// One hadith of a collection.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Hadith {
    /// Number in the collection (the source's own numbering).
    pub number: u32,
    /// The Arabic text with its vowel marks.
    pub text: String,
}

/// One hadith search result.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct HadithHit {
    /// The matching hadith.
    pub hadith: Hadith,
    /// bm25 relevance; lower is better.
    pub rank: f64,
}

fn hadith_from(row: &Row<'_>) -> rusqlite::Result<Hadith> {
    Ok(Hadith {
        number: row.get(0)?,
        text: row.get(1)?,
    })
}

impl Pack {
    fn require_hadith(&self) -> Result<(), Error> {
        match self.manifest().kind {
            PackKind::Hadith => Ok(()),
            other => Err(Error::Invalid(format!(
                "pack {:?} is a {other:?} pack, not a hadith pack",
                self.manifest().id
            ))),
        }
    }

    /// The hadith numbered `number`, if the collection has it.
    ///
    /// # Errors
    ///
    /// [`Error::Invalid`] if this is not a hadith pack, [`Error::Sqlite`] on database errors.
    pub fn hadith(&self, number: u32) -> Result<Option<Hadith>, Error> {
        self.require_hadith()?;
        let mut stmt = self
            .conn()
            .prepare_cached("SELECT number, text FROM hadith WHERE number = ?1")?;
        let mut rows = stmt.query_map([number], hadith_from)?;
        Ok(rows.next().transpose()?)
    }

    /// Up to `limit` hadith starting at number `from`, in order.
    ///
    /// # Errors
    ///
    /// As [`Pack::hadith`].
    pub fn hadith_range(&self, from: u32, limit: u32) -> Result<Vec<Hadith>, Error> {
        self.require_hadith()?;
        let mut stmt = self.conn().prepare_cached(
            "SELECT number, text FROM hadith WHERE number >= ?1 ORDER BY number LIMIT ?2",
        )?;
        let rows = stmt.query_map(params![from, limit.clamp(1, 500)], hadith_from)?;
        Ok(rows.collect::<Result<Vec<_>, _>>()?)
    }

    /// Full-text search over the collection. Best matches first; an empty query returns nothing.
    ///
    /// # Errors
    ///
    /// As [`Pack::hadith`].
    pub fn search_hadith(
        &self,
        query: &str,
        options: &SearchOptions,
    ) -> Result<Vec<HadithHit>, Error> {
        self.require_hadith()?;
        let Some(expression) = fts_query(query, options) else {
            return Ok(Vec::new());
        };
        let limit = i64::try_from(options.limit.clamp(1, 200)).unwrap_or(20);
        let mut stmt = self.conn().prepare_cached(
            "SELECT h.number, h.text, bm25(hadith_fts) AS rank
             FROM hadith_fts JOIN hadith h ON h.number = hadith_fts.rowid
             WHERE hadith_fts MATCH ?1
             ORDER BY rank, h.number
             LIMIT ?2",
        )?;
        let hits = stmt.query_map(params![expression, limit], |row| {
            Ok(HadithHit {
                hadith: hadith_from(row)?,
                rank: row.get(2)?,
            })
        })?;
        Ok(hits.collect::<Result<Vec<_>, _>>()?)
    }
}
