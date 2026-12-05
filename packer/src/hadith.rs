//! Reads an Open-Hadith-Data collection (`"number","text"[,"commentary"]` CSV) into hadith.

use std::path::Path;

use anyhow::{Context, Result, bail, ensure};
use muslimn_pack::Hadith;

/// Splits RFC 4180 CSV into records of fields: quoted fields may hold commas, newlines and doubled
/// quotes. Only what the upstream files use; a stray quote in an unquoted field is an error.
pub(crate) fn parse_csv(input: &str) -> Result<Vec<Vec<String>>> {
    let mut records = Vec::new();
    let mut record: Vec<String> = Vec::new();
    let mut field = String::new();
    let mut chars = input.chars().peekable();
    let mut quoted = false;
    let mut started = false; // the current field has begun (so an empty `""` still counts)
    while let Some(c) = chars.next() {
        if quoted {
            match c {
                '"' if chars.peek() == Some(&'"') => {
                    chars.next();
                    field.push('"');
                }
                '"' => quoted = false,
                _ => field.push(c),
            }
            continue;
        }
        match c {
            '"' if field.is_empty() && !started => {
                quoted = true;
                started = true;
            }
            '"' => bail!("a quote inside an unquoted field"),
            ',' => {
                record.push(std::mem::take(&mut field));
                started = false;
            }
            '\r' => {}
            '\n' => {
                if started || !field.is_empty() || !record.is_empty() {
                    record.push(std::mem::take(&mut field));
                    records.push(std::mem::take(&mut record));
                }
                started = false;
            }
            _ => {
                field.push(c);
                started = true;
            }
        }
    }
    ensure!(!quoted, "the file ends inside a quoted field");
    if started || !field.is_empty() || !record.is_empty() {
        record.push(field);
        records.push(record);
    }
    Ok(records)
}

/// Display form of a hadith text: the upstream's invisible right-to-left marks (U+200F/U+200E,
/// wrapped around highlighted words) are dropped and whitespace runs collapse to one space. The
/// words and vowel marks are untouched.
pub(crate) fn clean(text: &str) -> String {
    text.split(|c: char| c.is_whitespace() || c == '\u{200f}' || c == '\u{200e}')
        .filter(|w| !w.is_empty())
        .collect::<Vec<_>>()
        .join(" ")
}

/// Reads one collection and checks it: numbers run 1..=`expected` with no gap and every text is
/// non-empty. The commentary column some files carry belongs to another work and is not read.
pub(crate) fn read_collection(path: &Path, expected: usize) -> Result<Vec<Hadith>> {
    let raw =
        std::fs::read_to_string(path).with_context(|| format!("reading {}", path.display()))?;
    let rows = parse_csv(raw.trim_start_matches('\u{feff}'))?;
    ensure!(
        rows.len() == expected,
        "{}: {} rows, sources.json says {expected}",
        path.display(),
        rows.len()
    );
    let mut out = Vec::with_capacity(rows.len());
    for (i, row) in rows.iter().enumerate() {
        let [number_field, text_field, ..] = row.as_slice() else {
            bail!("row {} has {} fields", i + 1, row.len());
        };
        let number: u32 = number_field
            .trim()
            .parse()
            .with_context(|| format!("row {}: number {number_field:?}", i + 1))?;
        ensure!(
            usize::try_from(number) == Ok(i + 1),
            "row {} carries number {number}: the numbering has a gap",
            i + 1
        );
        let text = clean(text_field);
        ensure!(!text.is_empty(), "hadith {number} has no text");
        out.push(Hadith { number, text });
    }
    Ok(out)
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]
    use super::*;

    #[test]
    fn parses_quotes_commas_and_newlines() {
        let rows = parse_csv("\"1\",\"a, \"\"b\"\"\nc\"\r\n\"2\",\"d\",\"\"\n").unwrap();
        assert_eq!(rows.len(), 2);
        assert_eq!(rows[0], ["1", "a, \"b\"\nc"]);
        assert_eq!(rows[1], ["2", "d", ""]);
        assert!(parse_csv("\"1\",\"open").is_err());
    }

    #[test]
    fn cleans_marks_and_spaces() {
        assert_eq!(clean("\u{200f} \u{200f}حَدَّثَنَا  \u{200f} x \n"), "حَدَّثَنَا x");
    }

    #[test]
    fn refuses_gaps_and_wrong_counts() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.csv");
        std::fs::write(&p, "\"1\",\"a\"\n\"3\",\"b\"\n").unwrap();
        assert!(read_collection(&p, 2).is_err());
        std::fs::write(&p, "\"1\",\"a\"\n\"2\",\"b\"\n").unwrap();
        assert_eq!(read_collection(&p, 2).unwrap().len(), 2);
        assert!(read_collection(&p, 3).is_err());
    }
}
