//! Reading a tajweed pack: which character ranges of an ayah follow which rule.

use std::collections::BTreeMap;

use rusqlite::params;
use serde::{Deserialize, Serialize};

use crate::error::Error;
use crate::manifest::PackKind;
use crate::reader::Pack;

/// Tajweed marks for the whole Quran, as the packer reads them: rule names, and per `"surah:ayah"`
/// a list of `[rule index, start, end]` (code points of the ayah text, `end` exclusive).
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct TajweedSet {
    /// Rule names; a mark refers to one by index.
    pub rules: Vec<String>,
    /// Marks by `"surah:ayah"`.
    pub ayat: BTreeMap<String, Vec<[u32; 3]>>,
}

/// The marks of one surah: rule names, and per ayah number `[rule index, start, end]` triples.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct TajweedSurah {
    /// Rule names; a mark refers to one by index.
    pub rules: Vec<String>,
    /// Marks by ayah number.
    pub ayat: BTreeMap<u16, Vec<[u32; 3]>>,
}

impl Pack {
    /// The tajweed marks of one surah.
    ///
    /// # Errors
    ///
    /// [`Error::Invalid`] if this is not a tajweed pack, [`Error::Sqlite`] on database errors.
    pub fn tajweed_surah(&self, surah: u16) -> Result<TajweedSurah, Error> {
        if self.manifest().kind != PackKind::Tajweed {
            return Err(Error::Invalid(format!(
                "pack {:?} is not a tajweed pack",
                self.manifest().id
            )));
        }
        let mut rules_stmt = self
            .conn()
            .prepare_cached("SELECT id, name FROM rule ORDER BY id")?;
        let mut ids: Vec<i64> = Vec::new();
        let mut rules = Vec::new();
        for row in
            rules_stmt.query_map([], |r| Ok((r.get::<_, i64>(0)?, r.get::<_, String>(1)?)))?
        {
            let (id, name) = row?;
            ids.push(id);
            rules.push(name);
        }
        let mut stmt = self.conn().prepare_cached(
            "SELECT ayah, start, end, rule FROM mark WHERE surah = ?1 ORDER BY ayah, start, end, rule",
        )?;
        let mut ayat: BTreeMap<u16, Vec<[u32; 3]>> = BTreeMap::new();
        let rows = stmt.query_map(params![surah], |r| {
            Ok((
                r.get::<_, u16>(0)?,
                r.get::<_, u32>(1)?,
                r.get::<_, u32>(2)?,
                r.get::<_, i64>(3)?,
            ))
        })?;
        for row in rows {
            let (ayah, start, end, rule) = row?;
            let index = ids.iter().position(|id| *id == rule).unwrap_or(0);
            ayat.entry(ayah)
                .or_default()
                .push([u32::try_from(index).unwrap_or(0), start, end]);
        }
        Ok(TajweedSurah { rules, ayat })
    }
}
