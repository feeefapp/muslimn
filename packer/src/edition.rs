//! Turns a QuranEnc SQLite edition (a translation or a tafsir) into the entries of an edition pack.

use std::path::Path;

use anyhow::{Context, Result, bail, ensure};
use muslimn_pack::Entry;
use rusqlite::{Connection, OpenFlags};

/// Reads `translations(id, sura, aya, translation, footnotes)` and checks it against the Quran it
/// explains: every ayah of every surah exactly once, in order, with the global ayah number as `id`
/// (QuranEnc's convention, observed for 2:255 = 262) and a non-empty text. Text and footnotes are
/// kept byte for byte: QuranEnc's terms forbid modifying them.
pub(crate) fn read_quranenc(path: &Path, ayat_per_surah: &[u16]) -> Result<Vec<Entry>> {
    ensure!(
        ayat_per_surah.len() == 114,
        "expected the ayah counts of 114 surahs, got {}",
        ayat_per_surah.len()
    );
    let conn = Connection::open_with_flags(path, OpenFlags::SQLITE_OPEN_READ_ONLY)
        .with_context(|| format!("opening {}", path.display()))?;
    let mut stmt = conn.prepare(
        "SELECT id, sura, aya, translation, footnotes FROM translations ORDER BY sura, aya",
    )?;
    let rows = stmt.query_map([], |row| {
        Ok((
            row.get::<_, i64>(0)?,
            row.get::<_, i64>(1)?,
            row.get::<_, i64>(2)?,
            row.get::<_, Option<String>>(3)?,
            row.get::<_, Option<String>>(4)?,
        ))
    })?;

    let mut entries = Vec::with_capacity(6236);
    let mut ordinal = 0i64;
    let mut expected = ayat_per_surah
        .iter()
        .zip(1u16..)
        .flat_map(|(&count, surah)| (1..=count).map(move |ayah| (surah, ayah)));
    for row in rows {
        let (id, sura, aya, text, footnotes) = row?;
        ordinal += 1;
        let Some((surah, ayah)) = expected.next() else {
            bail!("more rows than ayat: extra row {sura}:{aya}");
        };
        ensure!(
            (i64::from(surah), i64::from(ayah)) == (sura, aya),
            "row {ordinal} is {sura}:{aya}, expected {surah}:{ayah}"
        );
        ensure!(
            id == ordinal,
            "{sura}:{aya} has id {id}, expected {ordinal}"
        );
        let text = text.unwrap_or_default();
        ensure!(!text.trim().is_empty(), "{sura}:{aya} has no text");
        entries.push(Entry {
            surah,
            first_ayah: ayah,
            last_ayah: ayah,
            text,
            footnotes: footnotes.filter(|f| !f.trim().is_empty()),
        });
    }
    if let Some((surah, ayah)) = expected.next() {
        bail!("the edition stops before {surah}:{ayah}");
    }
    Ok(entries)
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]
    use super::*;

    fn fixture(rows: &[(i64, i64, i64, &str)]) -> (tempfile::TempDir, std::path::PathBuf) {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("e.sqlite");
        let conn = Connection::open(&path).unwrap();
        conn.execute_batch(
            "CREATE TABLE translations (id INTEGER PRIMARY KEY, sura INTEGER, aya INTEGER, translation TEXT, footnotes TEXT);",
        )
        .unwrap();
        for (id, sura, aya, text) in rows {
            conn.execute(
                "INSERT INTO translations VALUES (?1, ?2, ?3, ?4, '')",
                rusqlite::params![id, sura, aya, text],
            )
            .unwrap();
        }
        (dir, path)
    }

    fn counts() -> Vec<u16> {
        let mut c = vec![0u16; 114];
        c[0] = 2; // a tiny Quran: surah 1 has two ayat, the rest none
        c
    }

    #[test]
    fn accepts_a_complete_edition() {
        let (_d, path) = fixture(&[(1, 1, 1, "a"), (2, 1, 2, "b")]);
        let entries = read_quranenc(&path, &counts()).unwrap();
        assert_eq!(entries.len(), 2);
        assert_eq!(entries[1].footnotes, None);
    }

    #[test]
    fn refuses_gaps_wrong_ids_and_empty_text() {
        let (_d, short) = fixture(&[(1, 1, 1, "a")]);
        assert!(read_quranenc(&short, &counts()).is_err());
        let (_d, skewed) = fixture(&[(1, 1, 1, "a"), (5, 1, 2, "b")]);
        assert!(read_quranenc(&skewed, &counts()).is_err());
        let (_d, empty) = fixture(&[(1, 1, 1, "a"), (2, 1, 2, " ")]);
        assert!(read_quranenc(&empty, &counts()).is_err());
        let (_d, extra) = fixture(&[(1, 1, 1, "a"), (2, 1, 2, "b"), (3, 1, 3, "c")]);
        assert!(read_quranenc(&extra, &counts()).is_err());
    }
}
