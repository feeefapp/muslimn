//! Quran types and queries on a `base` pack.

use muslimn_core::text::search_tokens;
use rusqlite::{OptionalExtension, Row, params};
use serde::{Deserialize, Serialize};

use crate::error::Error;
use crate::reader::Pack;

/// Where a surah was revealed (the classical Meccan/Medinan classification).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Place {
    /// Revealed before the Hijra.
    Meccan,
    /// Revealed after the Hijra.
    Medinan,
}

/// A surah's metadata.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Surah {
    /// 1..=114.
    pub id: u16,
    /// Arabic name.
    pub name_ar: String,
    /// Latin transliteration (`Al-Fatihah`).
    pub name_translit: String,
    /// English meaning (`The Opening`).
    pub name_meaning: String,
    /// Meccan or Medinan.
    pub place: Place,
    /// Position in order of revelation, 1..=114.
    pub revelation_order: u16,
    /// Number of ayat.
    pub ayah_count: u16,
}

/// One ayah with its position metadata. `text` is the upstream Uthmani text, untouched.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Ayah {
    /// Surah number, 1..=114.
    pub surah: u16,
    /// Ayah number within the surah, 1-based.
    pub number: u16,
    /// Position in the whole Quran, 1..=6236.
    pub ordinal: u16,
    /// Juz, 1..=30.
    pub juz: u8,
    /// Hizb quarter (rub' al-hizb), 1..=240.
    pub hizb_quarter: u16,
    /// Page of the Madinah mushaf, 1..=604.
    pub page: u16,
    /// `recommended` or `obligatory` if this ayah has a prostration, else `None`.
    pub sajdah: Option<String>,
    /// The ayah text exactly as in the source.
    pub text: String,
}

/// One search result.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct SearchHit {
    /// Surah number.
    pub surah: u16,
    /// Ayah number.
    pub number: u16,
    /// Global ayah position, 1..=6236.
    pub ordinal: u16,
    /// bm25 relevance; lower is better. Only meaningful for ordering within one result list.
    pub rank: f64,
}

/// Search tuning.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct SearchOptions {
    /// Maximum results, clamped to `1..=200`.
    pub limit: usize,
    /// Treat the last word as a prefix (search-as-you-type).
    pub prefix: bool,
    /// Require the words to appear next to each other, in order.
    pub phrase: bool,
}

impl Default for SearchOptions {
    fn default() -> Self {
        Self {
            limit: 20,
            prefix: true,
            phrase: false,
        }
    }
}

/// Builds the FTS5 `MATCH` expression for a user query, or `None` if it has no searchable words.
///
/// Every token is double-quoted, so user input can never inject FTS5 syntax; tokens contain only
/// letters and digits by construction.
#[must_use]
pub fn fts_query(query: &str, options: &SearchOptions) -> Option<String> {
    let tokens = search_tokens(query);
    let (last, _) = tokens.split_last()?;
    let quoted = |t: &str| format!("\"{t}\"");
    if options.phrase {
        let phrase = tokens.join(" ");
        return Some(if options.prefix {
            format!("\"{phrase}\"*")
        } else {
            format!("\"{phrase}\"")
        });
    }
    let mut parts: Vec<String> = tokens.iter().map(|t| quoted(t)).collect();
    if options.prefix
        && let Some(slot) = parts.last_mut()
    {
        *slot = format!("{}*", quoted(last));
    }
    Some(parts.join(" "))
}

/// A parsed `quran:<surah>:<ayah>[-<last>]` reference (the form the AI emits).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct AyahRange {
    /// Surah number.
    pub surah: u16,
    /// First ayah.
    pub from: u16,
    /// Last ayah (equals `from` for a single ayah).
    pub to: u16,
}

impl AyahRange {
    /// Parses `quran:2:255`, `2:255` or `quran:2:255-257`. Does not check the numbers exist in a
    /// pack; [`Pack::range`] does.
    ///
    /// # Errors
    ///
    /// [`Error::InvalidArgument`] for anything that is not that shape.
    pub fn parse(reference: &str) -> Result<Self, Error> {
        let bad = || Error::InvalidArgument(format!("not a quran reference: {reference:?}"));
        let body = reference.strip_prefix("quran:").unwrap_or(reference);
        let (surah, rest) = body.split_once(':').ok_or_else(bad)?;
        let (from, to) = match rest.split_once('-') {
            Some((a, b)) => (a, b),
            None => (rest, rest),
        };
        let num = |s: &str| s.parse::<u16>().map_err(|_| bad());
        let range = AyahRange {
            surah: num(surah)?,
            from: num(from)?,
            to: num(to)?,
        };
        if range.surah == 0 || range.from == 0 || range.to < range.from {
            return Err(bad());
        }
        Ok(range)
    }
}

const AYAH_COLUMNS: &str = "surah, number, ordinal, juz, hizb_quarter, page, sajdah, text";

fn ayah_from_row(row: &Row<'_>) -> rusqlite::Result<Ayah> {
    Ok(Ayah {
        surah: row.get(0)?,
        number: row.get(1)?,
        ordinal: row.get(2)?,
        juz: row.get(3)?,
        hizb_quarter: row.get(4)?,
        page: row.get(5)?,
        sajdah: row.get(6)?,
        text: row.get(7)?,
    })
}

impl Pack {
    /// All 114 surahs in mushaf order.
    ///
    /// # Errors
    ///
    /// [`Error::Sqlite`] on database errors.
    pub fn surahs(&self) -> Result<Vec<Surah>, Error> {
        let mut stmt = self.conn().prepare_cached(
            "SELECT id, name_ar, name_translit, name_meaning, place, revelation_order, ayah_count
             FROM surah ORDER BY id",
        )?;
        let rows = stmt.query_map([], |row| {
            let place: String = row.get(4)?;
            Ok(Surah {
                id: row.get(0)?,
                name_ar: row.get(1)?,
                name_translit: row.get(2)?,
                name_meaning: row.get(3)?,
                place: if place == "meccan" {
                    Place::Meccan
                } else {
                    Place::Medinan
                },
                revelation_order: row.get(5)?,
                ayah_count: row.get(6)?,
            })
        })?;
        Ok(rows.collect::<Result<Vec<_>, _>>()?)
    }

    /// One ayah.
    ///
    /// # Errors
    ///
    /// [`Error::NotFound`] if the surah/ayah does not exist.
    pub fn ayah(&self, surah: u16, number: u16) -> Result<Ayah, Error> {
        let mut stmt = self.conn().prepare_cached(&format!(
            "SELECT {AYAH_COLUMNS} FROM ayah WHERE surah = ?1 AND number = ?2"
        ))?;
        stmt.query_row(params![surah, number], ayah_from_row)
            .optional()?
            .ok_or_else(|| Error::NotFound(format!("ayah {surah}:{number}")))
    }

    /// Consecutive ayat `from..=to` of one surah.
    ///
    /// # Errors
    ///
    /// [`Error::NotFound`] if the range is empty or runs past the end of the surah,
    /// [`Error::InvalidArgument`] for an inverted range.
    pub fn range(&self, surah: u16, from: u16, to: u16) -> Result<Vec<Ayah>, Error> {
        if from == 0 || to < from {
            return Err(Error::InvalidArgument(format!(
                "bad ayah range {from}-{to}"
            )));
        }
        let mut stmt = self.conn().prepare_cached(&format!(
            "SELECT {AYAH_COLUMNS} FROM ayah WHERE surah = ?1 AND number BETWEEN ?2 AND ?3 ORDER BY number"
        ))?;
        let ayat = stmt
            .query_map(params![surah, from, to], ayah_from_row)?
            .collect::<Result<Vec<_>, _>>()?;
        if ayat.len() != usize::from(to - from) + 1 {
            return Err(Error::NotFound(format!("ayat {surah}:{from}-{to}")));
        }
        Ok(ayat)
    }

    /// Resolves a parsed reference to its ayat.
    ///
    /// # Errors
    ///
    /// Same as [`Pack::range`].
    pub fn resolve(&self, reference: &AyahRange) -> Result<Vec<Ayah>, Error> {
        self.range(reference.surah, reference.from, reference.to)
    }

    /// Every ayah of a surah.
    ///
    /// # Errors
    ///
    /// [`Error::NotFound`] for an unknown surah.
    pub fn surah_ayat(&self, surah: u16) -> Result<Vec<Ayah>, Error> {
        let mut stmt = self.conn().prepare_cached(&format!(
            "SELECT {AYAH_COLUMNS} FROM ayah WHERE surah = ?1 ORDER BY number"
        ))?;
        let ayat = stmt
            .query_map([surah], ayah_from_row)?
            .collect::<Result<Vec<_>, _>>()?;
        if ayat.is_empty() {
            return Err(Error::NotFound(format!("surah {surah}")));
        }
        Ok(ayat)
    }

    /// The ayat on a page of the Madinah mushaf (1..=604), in reading order.
    ///
    /// # Errors
    ///
    /// [`Error::NotFound`] for a page with no ayat.
    pub fn page(&self, page: u16) -> Result<Vec<Ayah>, Error> {
        let mut stmt = self.conn().prepare_cached(&format!(
            "SELECT {AYAH_COLUMNS} FROM ayah WHERE page = ?1 ORDER BY ordinal"
        ))?;
        let ayat = stmt
            .query_map([page], ayah_from_row)?
            .collect::<Result<Vec<_>, _>>()?;
        if ayat.is_empty() {
            return Err(Error::NotFound(format!("page {page}")));
        }
        Ok(ayat)
    }

    /// The ayat of a juz (1..=30), in reading order.
    ///
    /// # Errors
    ///
    /// [`Error::NotFound`] for a juz with no ayat.
    pub fn juz(&self, juz: u8) -> Result<Vec<Ayah>, Error> {
        let mut stmt = self.conn().prepare_cached(&format!(
            "SELECT {AYAH_COLUMNS} FROM ayah WHERE juz = ?1 ORDER BY ordinal"
        ))?;
        let ayat = stmt
            .query_map([juz], ayah_from_row)?
            .collect::<Result<Vec<_>, _>>()?;
        if ayat.is_empty() {
            return Err(Error::NotFound(format!("juz {juz}")));
        }
        Ok(ayat)
    }

    /// Full-text search over the normalized Arabic text. Returns best matches first; an empty or
    /// punctuation-only query returns no results rather than an error.
    ///
    /// # Errors
    ///
    /// [`Error::Sqlite`] on database errors.
    pub fn search_quran(
        &self,
        query: &str,
        options: &SearchOptions,
    ) -> Result<Vec<SearchHit>, Error> {
        let Some(expression) = fts_query(query, options) else {
            return Ok(Vec::new());
        };
        let limit = i64::try_from(options.limit.clamp(1, 200)).unwrap_or(20);
        let mut stmt = self.conn().prepare_cached(
            "SELECT a.surah, a.number, a.ordinal, bm25(ayah_fts) AS rank
             FROM ayah_fts JOIN ayah a ON a.ordinal = ayah_fts.rowid
             WHERE ayah_fts MATCH ?1
             ORDER BY rank, a.ordinal
             LIMIT ?2",
        )?;
        let hits = stmt.query_map(params![expression, limit], |row| {
            Ok(SearchHit {
                surah: row.get(0)?,
                number: row.get(1)?,
                ordinal: row.get(2)?,
                rank: row.get(3)?,
            })
        })?;
        Ok(hits.collect::<Result<Vec<_>, _>>()?)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn fts_query_quotes_and_prefixes() {
        let o = SearchOptions::default();
        assert_eq!(
            fts_query("الرحمن الرحيم", &o).as_deref(),
            Some("\"الرحمن\" \"الرحيم\"*")
        );
        let exact = SearchOptions { prefix: false, ..o };
        assert_eq!(fts_query("الرَّحْمَٰنِ", &exact).as_deref(), Some("\"الرحمن\""));
        let phrase = SearchOptions {
            phrase: true,
            prefix: false,
            ..o
        };
        assert_eq!(
            fts_query("بسم الله", &phrase).as_deref(),
            Some("\"بسم الله\"")
        );
        assert_eq!(fts_query("  ،! ", &o), None);
    }

    #[test]
    fn fts_query_cannot_inject_syntax() {
        let q = fts_query("a\" OR \"b NEAR(c) -d*", &SearchOptions::default()).unwrap();
        assert!(!q.contains(" OR ") && !q.contains("NEAR("), "{q}");
        assert!(q.chars().filter(|&c| c == '"').count() % 2 == 0, "{q}");
    }

    #[test]
    fn parses_references() {
        assert_eq!(
            AyahRange::parse("quran:2:255").unwrap(),
            AyahRange {
                surah: 2,
                from: 255,
                to: 255
            }
        );
        assert_eq!(
            AyahRange::parse("112:1-4").unwrap(),
            AyahRange {
                surah: 112,
                from: 1,
                to: 4
            }
        );
        for bad in [
            "",
            "quran:2",
            "quran:0:1",
            "quran:2:0",
            "quran:2:5-3",
            "hadith:bukhari:1",
            "quran:a:b",
            "2:255-",
        ] {
            assert!(AyahRange::parse(bad).is_err(), "{bad}");
        }
    }
}
