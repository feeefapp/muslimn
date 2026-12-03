//! Turns the two Tanzil files into the rows of the base pack.

use anyhow::{Result, bail, ensure};
use muslimn_pack::{Ayah, Place, Surah};

use crate::tanzil::{Pos, TanzilMeta, TanzilText, split_basmala};

/// Surah 1 counts the basmala as its ayah 1; surah 9 has none; every other surah opens with it
/// before ayah 1 without counting it.
const FATIHA: u16 = 1;
const TAWBA: u16 = 9;

/// Upstream typos in the basmala that opens a surah, found by running the packer on the real file.
///
/// Tanzil v1.1 spells the basmala of surahs 95 and 97 with a stray shadda on the ba (`بِّسْمِ`).
/// The basmala is removed from the ayah text anyway, so accepting the variant here leaves the
/// stored text of 95:1 and 97:1 exactly as delivered. Any other deviation still fails the build.
fn known_basmala_variant(surah: u16, basmala: &str) -> Option<String> {
    const BA_KASRA: &str = "\u{0628}\u{0650}";
    const BA_SHADDA_KASRA: &str = "\u{0628}\u{0651}\u{0650}";
    match surah {
        95 | 97 => basmala
            .strip_prefix(BA_KASRA)
            .map(|rest| format!("{BA_SHADDA_KASRA}{rest}")),
        _ => None,
    }
}

/// The assembled Quran plus the one basmala string.
#[derive(Debug, Clone)]
pub(crate) struct Quran {
    pub(crate) surahs: Vec<Surah>,
    pub(crate) ayat: Vec<Ayah>,
    /// The basmala exactly as spelled in al-Fatiha 1:1 of the source.
    pub(crate) basmala: String,
}

pub(crate) fn assemble(text: &TanzilText, meta: &TanzilMeta) -> Result<Quran> {
    let first = text.ayat.first();
    ensure!(
        first.is_some_and(|a| a.surah == 1 && a.number == 1),
        "the text must start with 1:1"
    );
    let basmala = first.map(|a| a.text.clone()).unwrap_or_default();

    let mut ayat = Vec::with_capacity(text.ayat.len());
    let (mut prev_surah, mut prev_number) = (0u16, 0u16);
    for (index, raw) in text.ayat.iter().enumerate() {
        // Lines must be in reading order with no gaps; a reordered or truncated file fails here.
        let ok = if raw.surah == prev_surah {
            raw.number == prev_number + 1
        } else {
            raw.surah == prev_surah + 1 && raw.number == 1
        };
        ensure!(
            ok,
            "line for {}:{} follows {prev_surah}:{prev_number}",
            raw.surah,
            raw.number
        );
        (prev_surah, prev_number) = (raw.surah, raw.number);

        let (had_basmala, body) = split_basmala(&raw.text, &basmala);
        let (had_basmala, body) = match known_basmala_variant(raw.surah, &basmala) {
            Some(variant) if !had_basmala && raw.number == 1 => split_basmala(&raw.text, &variant),
            _ => (had_basmala, body),
        };
        let body = match (raw.surah, raw.number) {
            (FATIHA, 1) => raw.text.as_str(),
            (TAWBA, 1) => {
                ensure!(!had_basmala, "9:1 must not start with the basmala");
                body
            }
            (_, 1) => {
                ensure!(had_basmala, "{}:1 must start with the basmala", raw.surah);
                ensure!(
                    !body.is_empty(),
                    "{}:1 has nothing after the basmala",
                    raw.surah
                );
                body
            }
            _ => {
                ensure!(
                    !had_basmala,
                    "{}:{} unexpectedly starts with the basmala",
                    raw.surah,
                    raw.number
                );
                body
            }
        };

        let pos = Pos {
            surah: raw.surah,
            ayah: raw.number,
        };
        let sajdah = meta
            .sajdas
            .iter()
            .find(|(p, _)| *p == pos)
            .map(|(_, kind)| kind.clone());
        if let Some(kind) = &sajdah {
            ensure!(
                kind == "recommended" || kind == "obligatory",
                "{pos:?}: unknown sajdah type {kind:?}"
            );
        }
        ayat.push(Ayah {
            surah: raw.surah,
            number: raw.number,
            ordinal: u16::try_from(index + 1)?,
            juz: u8::try_from(division(&meta.juz, pos)?)?,
            hizb_quarter: division(&meta.quarters, pos)?,
            page: division(&meta.pages, pos)?,
            sajdah,
            text: body.to_owned(),
        });
    }

    let mut surahs = Vec::with_capacity(meta.suras.len());
    for s in &meta.suras {
        surahs.push(Surah {
            id: s.index,
            name_ar: s.name.clone(),
            name_translit: s.tname.clone(),
            name_meaning: s.ename.clone(),
            place: if s.meccan {
                Place::Meccan
            } else {
                Place::Medinan
            },
            revelation_order: s.order,
            ayah_count: s.ayas,
        });
    }
    surahs.sort_by_key(|s| s.id);
    Ok(Quran {
        surahs,
        ayat,
        basmala,
    })
}

/// The 1-based number of the division (juz, quarter, page) that contains `pos`, given the sorted
/// list of where each division starts.
fn division(starts: &[Pos], pos: Pos) -> Result<u16> {
    if !starts.is_sorted_by(|a, b| a < b) {
        bail!("division starts are not strictly increasing");
    }
    let count = starts.partition_point(|start| *start <= pos);
    ensure!(count > 0, "{pos:?} is before the first division start");
    Ok(u16::try_from(count)?)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::tanzil::{RawAyah, SuraMeta};

    fn meta() -> TanzilMeta {
        let sura = |index, ayas, name: &str| SuraMeta {
            index,
            ayas,
            name: name.into(),
            tname: name.into(),
            ename: name.into(),
            meccan: true,
            order: index,
        };
        TanzilMeta {
            suras: vec![sura(1, 2, "A"), sura(2, 2, "B"), sura(9, 1, "T")],
            juz: vec![Pos { surah: 1, ayah: 1 }, Pos { surah: 2, ayah: 2 }],
            quarters: vec![Pos { surah: 1, ayah: 1 }],
            pages: vec![Pos { surah: 1, ayah: 1 }, Pos { surah: 2, ayah: 1 }],
            sajdas: vec![(Pos { surah: 2, ayah: 2 }, "recommended".into())],
        }
    }

    fn raw(surah: u16, number: u16, text: &str) -> RawAyah {
        RawAyah {
            surah,
            number,
            text: text.into(),
        }
    }

    fn text(ayat: Vec<RawAyah>) -> TanzilText {
        TanzilText {
            ayat,
            notice: "n".into(),
        }
    }

    const B: &str = "بسم الله";

    #[test]
    fn strips_basmala_and_assigns_positions() {
        let t = text(vec![
            raw(1, 1, B),
            raw(1, 2, "حمد"),
            raw(2, 1, "بسم الله الم"),
            raw(2, 2, "ذلك"),
        ]);
        let q = assemble(&t, &meta()).unwrap();
        assert_eq!(q.basmala, B);
        assert_eq!(q.ayat[0].text, B, "al-Fatiha 1:1 is the basmala itself");
        assert_eq!(q.ayat[2].text, "الم", "basmala removed from 2:1");
        assert_eq!(
            q.ayat.iter().map(|a| a.ordinal).collect::<Vec<_>>(),
            vec![1, 2, 3, 4]
        );
        assert_eq!(
            q.ayat.iter().map(|a| a.juz).collect::<Vec<_>>(),
            vec![1, 1, 1, 2]
        );
        assert_eq!(
            q.ayat.iter().map(|a| a.page).collect::<Vec<_>>(),
            vec![1, 1, 2, 2]
        );
        assert_eq!(q.ayat[3].sajdah.as_deref(), Some("recommended"));
        assert_eq!(q.ayat[2].sajdah, None);
    }

    #[test]
    fn at_tawba_has_no_basmala() {
        let one = Pos { surah: 1, ayah: 1 };
        let flat = TanzilMeta {
            juz: vec![one],
            quarters: vec![one],
            pages: vec![one],
            sajdas: vec![],
            ..meta()
        };
        // Surahs 1..=9 with one ayah each: only 1:1 and 9:1 differ from the "basmala + body" rule.
        let surahs = |nine: &str| {
            let mut ayat = vec![raw(1, 1, B)];
            ayat.extend((2..=8).map(|n| raw(n, 1, &format!("{B} s{n}"))));
            ayat.push(raw(9, 1, nine));
            text(ayat)
        };

        let q = assemble(&surahs("براءة"), &flat).unwrap();
        assert_eq!(q.ayat[7].text, "s8", "basmala removed before 8:1");
        assert_eq!(q.ayat[8].text, "براءة", "9:1 is kept verbatim");

        let err = assemble(&surahs(&format!("{B} براءة")), &flat).unwrap_err();
        assert!(err.to_string().contains("9:1 must not start"), "{err}");
    }

    #[test]
    fn accepts_the_known_basmala_typo_only_in_95_and_97() {
        // The real Fatiha 1:1 spelling, and Tanzil's variant with a shadda on the ba.
        let canonical = "\u{0628}\u{0650}\u{0633}\u{0652}\u{0645}\u{0650} \u{0671}\u{0644}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650}";
        let typo = "\u{0628}\u{0651}\u{0650}\u{0633}\u{0652}\u{0645}\u{0650} \u{0671}\u{0644}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650}";
        for surah in [95, 97] {
            assert_eq!(
                known_basmala_variant(surah, canonical).as_deref(),
                Some(typo),
                "variant is derived from the canonical basmala"
            );
        }
        assert_eq!(known_basmala_variant(94, canonical), None);
        assert_eq!(known_basmala_variant(95, "other"), None);

        let one = Pos { surah: 1, ayah: 1 };
        let flat = TanzilMeta {
            juz: vec![one],
            quarters: vec![one],
            pages: vec![one],
            sajdas: vec![],
            ..meta()
        };
        let mut ayat = vec![raw(1, 1, canonical)];
        ayat.extend((2..=8).map(|n| raw(n, 1, &format!("{canonical} s{n}"))));
        ayat.push(raw(9, 1, "براءة"));
        let q = assemble(&text(ayat), &flat).unwrap();
        assert_eq!(q.ayat[1].text, "s2");
    }

    #[test]
    fn rejects_gaps_reordering_and_missing_basmala() {
        let missing_ayah = text(vec![raw(1, 1, B), raw(1, 3, "x")]);
        assert!(assemble(&missing_ayah, &meta()).is_err());
        let swapped = text(vec![raw(1, 1, B), raw(2, 1, "بسم الله y"), raw(1, 2, "x")]);
        assert!(assemble(&swapped, &meta()).is_err());
        let no_basmala = text(vec![raw(1, 1, B), raw(1, 2, "x"), raw(2, 1, "الم")]);
        assert!(
            assemble(&no_basmala, &meta())
                .unwrap_err()
                .to_string()
                .contains("must start with the basmala")
        );
        let stray = text(vec![raw(1, 1, B), raw(1, 2, "بسم الله x")]);
        assert!(
            assemble(&stray, &meta())
                .unwrap_err()
                .to_string()
                .contains("unexpectedly")
        );
        let wrong_start = text(vec![raw(1, 2, "x")]);
        assert!(assemble(&wrong_start, &meta()).is_err());
    }

    #[test]
    fn division_rejects_unsorted_starts() {
        let unsorted = [Pos { surah: 2, ayah: 1 }, Pos { surah: 1, ayah: 1 }];
        assert!(division(&unsorted, Pos { surah: 2, ayah: 5 }).is_err());
        assert!(division(&[Pos { surah: 2, ayah: 1 }], Pos { surah: 1, ayah: 1 }).is_err());
    }
}
