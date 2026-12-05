//! Reading an adhkar pack: sections of short supplications.

use rusqlite::{Row, params};
use serde::{Deserialize, Serialize};

use crate::error::Error;
use crate::manifest::PackKind;
use crate::reader::Pack;

/// A text in the three app languages.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Titles {
    /// Arabic.
    pub ar: String,
    /// English.
    pub en: String,
    /// French.
    pub fr: String,
}

/// A group of adhkar (morning and evening, after the prayer...).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct AdhkarSection {
    /// Stable id, kebab-case.
    pub id: String,
    /// Name in each language.
    pub title: Titles,
}

/// Where a hadith-sourced text was cut from.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct HadithSource {
    /// Pack id, `hadith-muslim`.
    pub pack: String,
    /// Hadith number in that pack.
    pub number: u32,
}

/// One dhikr or dua.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct AdhkarItem {
    /// Stable id, kebab-case.
    pub id: String,
    /// Section it belongs to.
    pub section: String,
    /// Reading order across the whole set.
    pub order: u32,
    /// How many times it is said.
    pub count: u32,
    /// Name in each language.
    pub title: Titles,
    /// A short instruction in each language, when the text alone is not enough.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub note: Option<Titles>,
    /// `[surah, first ayah, last ayah]`: the text is the Quran's, read from the base pack.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub quran: Option<[u16; 3]>,
    /// The Arabic text, for a hadith-sourced item.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub text: Option<String>,
    /// The hadith the text comes from.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub source: Option<HadithSource>,
    /// The text is a short phrase typed to match the source's wording, not cut from it.
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub literal: bool,
}

/// A whole adhkar set, as `data/adhkar/adhkar.json` holds it.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct AdhkarSet {
    /// Content version, `YYYY.MM.N`.
    pub version: String,
    /// Sections in display order.
    pub sections: Vec<AdhkarSection>,
    /// Items in reading order.
    pub items: Vec<AdhkarItem>,
}

fn titles(row: &Row<'_>, first: usize) -> rusqlite::Result<Titles> {
    Ok(Titles {
        ar: row.get(first)?,
        en: row.get(first + 1)?,
        fr: row.get(first + 2)?,
    })
}

impl Pack {
    fn require_adhkar(&self) -> Result<(), Error> {
        match self.manifest().kind {
            PackKind::Adhkar => Ok(()),
            other => Err(Error::Invalid(format!(
                "pack {:?} is a {other:?} pack, not an adhkar pack",
                self.manifest().id
            ))),
        }
    }

    /// Every section in display order.
    ///
    /// # Errors
    ///
    /// [`Error::Invalid`] if this is not an adhkar pack, [`Error::Sqlite`] on database errors.
    pub fn adhkar_sections(&self) -> Result<Vec<AdhkarSection>, Error> {
        self.require_adhkar()?;
        let mut stmt = self
            .conn()
            .prepare_cached("SELECT id, title_ar, title_en, title_fr FROM section ORDER BY ord")?;
        let rows = stmt.query_map([], |row| {
            Ok(AdhkarSection {
                id: row.get(0)?,
                title: titles(row, 1)?,
            })
        })?;
        Ok(rows.collect::<Result<Vec<_>, _>>()?)
    }

    /// The items of `section` in reading order.
    ///
    /// # Errors
    ///
    /// As [`Pack::adhkar_sections`].
    pub fn adhkar_items(&self, section: &str) -> Result<Vec<AdhkarItem>, Error> {
        self.require_adhkar()?;
        let mut stmt = self.conn().prepare_cached(
            "SELECT id, section, ord, count, title_ar, title_en, title_fr, note_ar, note_en, note_fr,
                    quran_surah, quran_from, quran_to, text, source_pack, source_number
             FROM item WHERE section = ?1 ORDER BY ord",
        )?;
        let rows = stmt.query_map(params![section], |row| {
            let note = match (row.get(7)?, row.get(8)?, row.get(9)?) {
                (Some(ar), Some(en), Some(fr)) => Some(Titles { ar, en, fr }),
                _ => None,
            };
            let quran = match (
                row.get::<_, Option<u16>>(10)?,
                row.get::<_, Option<u16>>(11)?,
                row.get::<_, Option<u16>>(12)?,
            ) {
                (Some(s), Some(a), Some(b)) => Some([s, a, b]),
                _ => None,
            };
            let source = match (
                row.get::<_, Option<String>>(14)?,
                row.get::<_, Option<u32>>(15)?,
            ) {
                (Some(pack), Some(number)) => Some(HadithSource { pack, number }),
                _ => None,
            };
            Ok(AdhkarItem {
                id: row.get(0)?,
                section: row.get(1)?,
                order: row.get(2)?,
                count: row.get(3)?,
                title: titles(row, 4)?,
                note,
                quran,
                text: row.get(13)?,
                source,
                literal: false,
            })
        })?;
        Ok(rows.collect::<Result<Vec<_>, _>>()?)
    }
}
