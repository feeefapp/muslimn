//! Integrity checks that fail the build. The numbers below are public knowledge about the Hafs
//! Quran, written down independently of any dataset, so a corrupt or truncated source cannot
//! quietly agree with itself.

use muslimn_pack::{Ayah, Surah};
use sha2::{Digest, Sha256};

/// Number of ayat in each surah (Hafs, Kufan count, 6,236 in total).
pub(crate) const AYAH_COUNTS: [u16; 114] = [
    7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135,
    112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85, 54, 53, 89,
    59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30,
    52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15,
    21, 11, 8, 8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6,
];

/// First ayah (surah, ayah) of each of the 30 juz.
pub(crate) const JUZ_STARTS: [(u16, u16); 30] = [
    (1, 1),
    (2, 142),
    (2, 253),
    (3, 93),
    (4, 24),
    (4, 148),
    (5, 82),
    (6, 111),
    (7, 88),
    (8, 41),
    (9, 93),
    (11, 6),
    (12, 53),
    (15, 1),
    (17, 1),
    (18, 75),
    (21, 1),
    (23, 1),
    (25, 21),
    (27, 56),
    (29, 46),
    (33, 31),
    (36, 28),
    (39, 32),
    (41, 47),
    (46, 1),
    (51, 31),
    (58, 1),
    (67, 1),
    (78, 1),
];

/// The 15 prostration ayat of the Quran (surah, ayah).
pub(crate) const SAJDAH_AYAT: [(u16, u16); 15] = [
    (7, 206),
    (13, 15),
    (16, 50),
    (17, 109),
    (19, 58),
    (22, 18),
    (22, 77),
    (25, 60),
    (27, 26),
    (32, 15),
    (38, 24),
    (41, 38),
    (53, 62),
    (84, 21),
    (96, 19),
];

/// A few ayat whose wording is pinned, as an independent content check against truncation, swapped
/// rows or the wrong edition. Compared by [`skeleton`], so the order of stacked marks (Tanzil writes
/// shadda before the vowel) does not matter; the exact bytes are pinned by [`text_digest`].
pub(crate) const SPOT_CHECKS: [(u16, u16, &str); 5] = [
    (1, 1, "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ"),
    (2, 1, "الٓمٓ"),
    (9, 1, "بَرَآءَةٌ مِّنَ ٱللَّهِ وَرَسُولِهِۦٓ إِلَى ٱلَّذِينَ عَٰهَدتُّم مِّنَ ٱلْمُشْرِكِينَ"),
    (112, 1, "قُلْ هُوَ ٱللَّهُ أَحَدٌ"),
    (114, 6, "مِنَ ٱلْجِنَّةِ وَٱلنَّاسِ"),
];

/// Quranic combining marks: harakat, shadda, sukun, dagger alef, and the Quranic annotation signs.
fn is_mark(c: char) -> bool {
    matches!(c, '\u{064B}'..='\u{065F}' | '\u{0670}' | '\u{06D6}'..='\u{06ED}')
}

/// `text` with alef-madda spelled as alef + maddah and every run of stacked marks sorted, so two
/// spellings of the same letters compare equal.
pub(crate) fn skeleton(text: &str) -> String {
    let mut out = String::with_capacity(text.len());
    let mut run: Vec<char> = Vec::new();
    let flush = |out: &mut String, run: &mut Vec<char>| {
        run.sort_unstable();
        out.extend(run.drain(..));
    };
    for c in text.chars() {
        if is_mark(c) {
            run.push(c);
        } else {
            flush(&mut out, &mut run);
            if c == '\u{0622}' {
                out.push('\u{0627}');
                run.push('\u{0653}');
            } else {
                out.push(c);
            }
        }
    }
    flush(&mut out, &mut run);
    out
}

/// sha256 over every ayah in order as `surah:number|text\n`. Pinned in `sources.json`.
#[must_use]
pub(crate) fn text_digest(ayat: &[Ayah]) -> String {
    let mut hasher = Sha256::new();
    for a in ayat {
        hasher.update(format!("{}:{}|{}\n", a.surah, a.number, a.text).as_bytes());
    }
    hex::encode(hasher.finalize())
}

/// Runs every structural check and returns the problems found (empty = healthy).
#[must_use]
pub(crate) fn check_quran(surahs: &[Surah], ayat: &[Ayah]) -> Vec<String> {
    let mut problems = Vec::new();
    let mut fail = |msg: String| problems.push(msg);

    // Surahs: 1..=114 with the known ayah counts.
    if surahs.len() != 114 {
        fail(format!("expected 114 surahs, found {}", surahs.len()));
    }
    for (i, s) in surahs.iter().enumerate() {
        if usize::from(s.id) != i + 1 {
            fail(format!(
                "surah list is not 1..=114 in order at position {}: id {}",
                i + 1,
                s.id
            ));
        }
        if let Some(&want) = AYAH_COUNTS.get(i)
            && s.ayah_count != want
        {
            fail(format!(
                "surah {} declares {} ayat, expected {want}",
                s.id, s.ayah_count
            ));
        }
        if s.name_ar.trim().is_empty()
            || s.name_translit.trim().is_empty()
            || s.name_meaning.trim().is_empty()
        {
            fail(format!("surah {} has an empty name", s.id));
        }
    }
    let mut orders: Vec<u16> = surahs.iter().map(|s| s.revelation_order).collect();
    orders.sort_unstable();
    if orders != (1..=114).collect::<Vec<u16>>() {
        fail("revelation orders are not a permutation of 1..=114".into());
    }

    // Ayat: 6,236, in order, each surah complete.
    let total: u32 = AYAH_COUNTS.iter().map(|&c| u32::from(c)).sum();
    if total != 6236 {
        fail(format!(
            "internal error: AYAH_COUNTS sums to {total}, not 6236"
        ));
    }
    if ayat.len() != 6236 {
        fail(format!("expected 6236 ayat, found {}", ayat.len()));
    }
    let mut per_surah = [0u16; 114];
    for (i, a) in ayat.iter().enumerate() {
        if usize::from(a.ordinal) != i + 1 {
            fail(format!("ordinal {} at position {}", a.ordinal, i + 1));
            break;
        }
        if let Some(n) = per_surah.get_mut(usize::from(a.surah).wrapping_sub(1)) {
            *n += 1;
            if a.number != *n {
                fail(format!(
                    "{}:{} is out of order (expected ayah {n})",
                    a.surah, a.number
                ));
                break;
            }
        } else {
            fail(format!("ayah with surah {}", a.surah));
            break;
        }
    }
    for (i, (&got, &want)) in per_surah.iter().zip(AYAH_COUNTS.iter()).enumerate() {
        if got != want {
            fail(format!("surah {} has {got} ayat, expected {want}", i + 1));
        }
    }

    // Text hygiene.
    for a in ayat {
        let t = &a.text;
        let bad = t.is_empty()
            || t.trim() != t
            || t.contains("  ")
            || t.chars()
                .any(|c| c.is_ascii_alphanumeric() || c == '|' || c == '<' || c == '>')
            || !muslimn_core::text::contains_arabic(t);
        if bad {
            fail(format!("{}:{} has malformed text {t:?}", a.surah, a.number));
        }
    }
    for (surah, number, expected) in SPOT_CHECKS {
        match ayat.iter().find(|a| a.surah == surah && a.number == number) {
            Some(a) if skeleton(&a.text) == skeleton(expected) => {}
            Some(a) => fail(format!(
                "{surah}:{number} text differs from the pinned text: {:?}",
                a.text
            )),
            None => fail(format!("{surah}:{number} is missing")),
        }
    }

    // Divisions: monotonic, complete, starting where tradition says.
    divisions(&mut problems, "juz", ayat, 30, |a| u16::from(a.juz));
    divisions(&mut problems, "hizb quarter", ayat, 240, |a| a.hizb_quarter);
    divisions(&mut problems, "page", ayat, 604, |a| a.page);
    for (i, &(s, n)) in JUZ_STARTS.iter().enumerate() {
        let juz = u8::try_from(i + 1).unwrap_or(0);
        let first = ayat.iter().find(|a| a.juz == juz);
        if first.map(|a| (a.surah, a.number)) != Some((s, n)) {
            problems.push(format!(
                "juz {juz} should start at {s}:{n}, starts at {:?}",
                first.map(|a| (a.surah, a.number))
            ));
        }
    }
    let mut sajdas: Vec<(u16, u16)> = ayat
        .iter()
        .filter(|a| a.sajdah.is_some())
        .map(|a| (a.surah, a.number))
        .collect();
    sajdas.sort_unstable();
    if sajdas != SAJDAH_AYAT {
        problems.push(format!(
            "sajdah ayat are {sajdas:?}, expected {SAJDAH_AYAT:?}"
        ));
    }
    problems
}

fn divisions(
    problems: &mut Vec<String>,
    name: &str,
    ayat: &[Ayah],
    count: u16,
    of: impl Fn(&Ayah) -> u16,
) {
    let values: Vec<u16> = ayat.iter().map(of).collect();
    if !values.is_sorted_by(|a, b| *b == *a || *b == *a + 1) {
        problems.push(format!("{name} numbers are not monotonic with no gaps"));
    }
    if values.first() != Some(&1) || values.last() != Some(&count) {
        problems.push(format!(
            "{name} must run from 1 to {count}, runs {:?} to {:?}",
            values.first(),
            values.last()
        ));
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reference_tables_are_self_consistent() {
        assert_eq!(AYAH_COUNTS.iter().map(|&c| u32::from(c)).sum::<u32>(), 6236);
        assert_eq!(AYAH_COUNTS.len(), 114);
        assert!(JUZ_STARTS.windows(2).all(|w| w[0] < w[1]));
        assert!(SAJDAH_AYAT.windows(2).all(|w| w[0] < w[1]));
        for &(s, n) in JUZ_STARTS.iter().chain(SAJDAH_AYAT.iter()) {
            assert!(
                n >= 1 && n <= AYAH_COUNTS[usize::from(s) - 1],
                "{s}:{n} is outside its surah"
            );
        }
    }

    #[test]
    fn digest_depends_on_every_byte_and_position() {
        let a = |text: &str| Ayah {
            surah: 1,
            number: 1,
            ordinal: 1,
            juz: 1,
            hizb_quarter: 1,
            page: 1,
            sajdah: None,
            text: text.into(),
        };
        assert_eq!(text_digest(&[a("x")]), text_digest(&[a("x")]));
        assert_ne!(text_digest(&[a("x")]), text_digest(&[a("y")]));
        assert_ne!(text_digest(&[a("x")]), text_digest(&[a("x "),]));
    }

    #[test]
    fn an_empty_quran_reports_problems() {
        let problems = check_quran(&[], &[]);
        assert!(problems.iter().any(|p| p.contains("114 surahs")));
        assert!(problems.iter().any(|p| p.contains("6236 ayat")));
    }

    #[test]
    fn skeleton_ignores_mark_order_but_not_letters() {
        // shadda + fatha vs fatha + shadda, and alef-madda vs alef + maddah.
        assert_eq!(
            skeleton("\u{0644}\u{0651}\u{064E}"),
            skeleton("\u{0644}\u{064E}\u{0651}")
        );
        assert_eq!(skeleton("\u{0622}"), skeleton("\u{0627}\u{0653}"));
        assert_ne!(skeleton("\u{0644}\u{064E}"), skeleton("\u{0644}\u{064F}"));
        assert_ne!(skeleton("\u{0644}"), skeleton("\u{0645}"));
    }
}
