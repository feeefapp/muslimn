//! Parsers for the two Tanzil files the base pack is built from.
//!
//! - `quran-uthmani.txt`: one ayah per line, `surah|ayah|text`, `#` comment lines. The first ayah
//!   of every surah except al-Fatiha and at-Tawba carries the basmala as a prefix; [`split_basmala`]
//!   separates it (the basmala is stored once, as the surah's opening, not as part of ayah 1).
//! - `quran-data.xml`: surah names and places, plus the start of every juz, hizb quarter and page,
//!   and the sajdah ayat.

use anyhow::{Context, Result, bail, ensure};

/// One line of the text file.
#[derive(Debug, Clone, PartialEq, Eq)]
pub(crate) struct RawAyah {
    pub(crate) surah: u16,
    pub(crate) number: u16,
    pub(crate) text: String,
}

/// The parsed text file.
#[derive(Debug, Clone)]
pub(crate) struct TanzilText {
    pub(crate) ayat: Vec<RawAyah>,
    /// The copyright block, verbatim, which the license requires us to carry.
    pub(crate) notice: String,
}

/// Parses `quran-uthmani.txt`.
pub(crate) fn parse_text(raw: &str) -> Result<TanzilText> {
    let mut ayat = Vec::new();
    let mut comments: Vec<&str> = Vec::new();
    for (index, line) in raw.lines().enumerate() {
        let line_no = index + 1;
        if let Some(comment) = line.strip_prefix('#') {
            comments.push(comment.strip_prefix(' ').unwrap_or(comment).trim_end());
            continue;
        }
        if line.trim().is_empty() {
            continue;
        }
        let mut parts = line.splitn(3, '|');
        let (Some(s), Some(a), Some(text)) = (parts.next(), parts.next(), parts.next()) else {
            bail!("line {line_no}: expected `surah|ayah|text`");
        };
        ayat.push(RawAyah {
            surah: s
                .parse()
                .with_context(|| format!("line {line_no}: surah {s:?}"))?,
            number: a
                .parse()
                .with_context(|| format!("line {line_no}: ayah {a:?}"))?,
            text: text.to_owned(),
        });
    }
    ensure!(!ayat.is_empty(), "no ayat found");
    // The license text sits in the file's comment block; keep the whole block, trimmed of blank ends.
    let notice = comments.join("\n").trim().to_owned();
    ensure!(
        notice.contains("Creative Commons Attribution") && notice.contains("tanzil.net"),
        "the copyright block is missing: refusing to build without the license notice"
    );
    Ok(TanzilText { ayat, notice })
}

/// Splits the basmala off the front of `text` if it is there.
///
/// Returns `(had_basmala, rest)`. The basmala is matched against the exact string taken from
/// al-Fatiha 1:1 of the same file, so no basmala spelling is hard-coded here.
pub(crate) fn split_basmala<'a>(text: &'a str, basmala: &str) -> (bool, &'a str) {
    match text.strip_prefix(basmala) {
        Some(rest) => match rest.strip_prefix(' ') {
            Some(rest) => (true, rest),
            None if rest.is_empty() => (true, rest),
            None => (false, text),
        },
        None => (false, text),
    }
}

/// A position in the Quran: a surah and ayah.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
pub(crate) struct Pos {
    pub(crate) surah: u16,
    pub(crate) ayah: u16,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub(crate) struct SuraMeta {
    pub(crate) index: u16,
    pub(crate) ayas: u16,
    pub(crate) name: String,
    pub(crate) tname: String,
    pub(crate) ename: String,
    pub(crate) meccan: bool,
    pub(crate) order: u16,
}

/// Where each numbered division starts, in order, 1-based by position in the vector.
#[derive(Debug, Clone)]
pub(crate) struct TanzilMeta {
    pub(crate) suras: Vec<SuraMeta>,
    pub(crate) juz: Vec<Pos>,
    pub(crate) quarters: Vec<Pos>,
    pub(crate) pages: Vec<Pos>,
    pub(crate) sajdas: Vec<(Pos, String)>,
}

/// Parses `quran-data.xml`.
pub(crate) fn parse_metadata(xml: &str) -> Result<TanzilMeta> {
    let doc = roxmltree::Document::parse(xml).context("quran-data.xml is not valid XML")?;
    let attr = |node: roxmltree::Node<'_, '_>, name: &str| -> Result<String> {
        node.attribute(name)
            .map(str::to_owned)
            .with_context(|| format!("<{}> is missing attribute {name:?}", node.tag_name().name()))
    };
    let num = |node: roxmltree::Node<'_, '_>, name: &str| -> Result<u16> {
        attr(node, name)?.parse().with_context(|| {
            format!(
                "<{}> attribute {name:?} is not a number",
                node.tag_name().name()
            )
        })
    };
    let pos = |node: roxmltree::Node<'_, '_>| -> Result<Pos> {
        Ok(Pos {
            surah: num(node, "sura")?,
            ayah: num(node, "aya")?,
        })
    };

    let mut suras = Vec::new();
    let (mut juz, mut quarters, mut pages, mut sajdas) =
        (Vec::new(), Vec::new(), Vec::new(), Vec::new());
    // Each list must be numbered 1..n in document order; remember the expected next index per list.
    let mut next = [1u16; 4];
    let mut expect = |slot: usize, node: roxmltree::Node<'_, '_>| -> Result<()> {
        let index = num(node, "index")?;
        let expected = next.get_mut(slot).context("unknown list slot")?;
        ensure!(
            index == *expected,
            "<{}> index {index} out of sequence (expected {expected})",
            node.tag_name().name(),
        );
        *expected += 1;
        Ok(())
    };
    for node in doc.descendants().filter(roxmltree::Node::is_element) {
        match node.tag_name().name() {
            "sura" => suras.push(SuraMeta {
                index: num(node, "index")?,
                ayas: num(node, "ayas")?,
                name: attr(node, "name")?,
                tname: attr(node, "tname")?,
                ename: attr(node, "ename")?,
                meccan: match attr(node, "type")?.as_str() {
                    "Meccan" => true,
                    "Medinan" => false,
                    other => bail!("<sura> type {other:?} is neither Meccan nor Medinan"),
                },
                order: num(node, "order")?,
            }),
            "juz" => {
                expect(0, node)?;
                juz.push(pos(node)?);
            }
            "quarter" => {
                expect(1, node)?;
                quarters.push(pos(node)?);
            }
            "page" => {
                expect(2, node)?;
                pages.push(pos(node)?);
            }
            "sajda" => {
                expect(3, node)?;
                sajdas.push((pos(node)?, attr(node, "type")?));
            }
            _ => {}
        }
    }
    Ok(TanzilMeta {
        suras,
        juz,
        quarters,
        pages,
        sajdas,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    const NOTICE: &str = "#  License: Creative Commons Attribution 3.0\n#  link to tanzil.net\n";

    #[test]
    fn parses_lines_and_keeps_the_notice() {
        let raw = format!("1|1|بِسْمِ\n1|2|ٱلْحَمْدُ\n\n{NOTICE}");
        let t = parse_text(&raw).unwrap();
        assert_eq!(t.ayat.len(), 2);
        assert_eq!(
            t.ayat[1],
            RawAyah {
                surah: 1,
                number: 2,
                text: "ٱلْحَمْدُ".into()
            }
        );
        assert!(t.notice.contains("Creative Commons Attribution 3.0"));
    }

    #[test]
    fn text_keeps_pipes_and_inner_spaces() {
        let t = parse_text(&format!("2|1|a | b  c\n{NOTICE}")).unwrap();
        assert_eq!(t.ayat[0].text, "a | b  c");
    }

    #[test]
    fn refuses_a_file_without_the_license_block() {
        assert!(parse_text("1|1|x\n").is_err());
    }

    #[test]
    fn rejects_malformed_lines() {
        for bad in ["1|x|text", "x|1|text", "1|1", "just text"] {
            assert!(parse_text(&format!("{bad}\n{NOTICE}")).is_err(), "{bad}");
        }
        assert!(parse_text(NOTICE).is_err());
    }

    #[test]
    fn basmala_split() {
        let b = "بِسْمِ ٱللَّهِ";
        assert_eq!(split_basmala("بِسْمِ ٱللَّهِ الٓمٓ", b), (true, "الٓمٓ"));
        assert_eq!(split_basmala("بِسْمِ ٱللَّهِ", b), (true, ""));
        assert_eq!(split_basmala("بَرَآءَةٌ", b), (false, "بَرَآءَةٌ"));
        // A word that merely starts with the same letters is not the basmala.
        assert_eq!(split_basmala("بِسْمِ ٱللَّهِالخ", b), (false, "بِسْمِ ٱللَّهِالخ"));
    }

    #[test]
    fn metadata_parses_and_checks_numbering() {
        let xml = r#"<quran><suras>
            <sura index="1" ayas="7" start="0" name="الفاتحة" tname="Al-Faatiha" ename="The Opening" type="Meccan" order="5" rukus="1"/>
            </suras><juzs><juz index="1" sura="1" aya="1"/><juz index="2" sura="2" aya="142"/></juzs>
            <pages><page index="1" sura="1" aya="1"/></pages>
            <hizbs><quarter index="1" sura="1" aya="1"/></hizbs>
            <sajdas><sajda index="1" sura="7" aya="206" type="recommended"/></sajdas></quran>"#;
        let m = parse_metadata(xml).unwrap();
        assert_eq!(m.suras.len(), 1);
        assert!(m.suras[0].meccan);
        assert_eq!(
            m.juz[1],
            Pos {
                surah: 2,
                ayah: 142
            }
        );
        assert_eq!(m.sajdas[0].1, "recommended");

        let skipped = xml.replace(r#"<juz index="2""#, r#"<juz index="3""#);
        assert!(
            parse_metadata(&skipped)
                .unwrap_err()
                .to_string()
                .contains("out of sequence")
        );
        assert!(parse_metadata(&xml.replace("Meccan", "Martian")).is_err());
        assert!(parse_metadata("<quran>").is_err());
    }
}
