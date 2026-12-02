//! Arabic text normalization for search keys.
//!
//! The Quran text itself is never modified (its exact bytes are the content). Search is done on a
//! second, *normalized* column built with [`normalize_arabic`]: both the stored text and the user's
//! query go through the same function, so a query typed without diacritics, with a plain alef or
//! with a Persian keyboard still finds the verse.
//!
//! What it does, in one pass:
//!
//! - removes vowel marks, shadda, sukun, dagger alef, tatweel, Quranic annotation marks (waqf
//!   signs, small letters, sajdah, rub el-hizb) and bidi/zero-width controls;
//! - folds alef forms (أ إ آ ٱ) to `ا`, alef maqsura `ى` and Persian yeh `ی` to `ي`,
//!   ta marbuta `ة` to `ه`, hamza carriers `ؤ` to `و` and `ئ` to `ي`, drops a lone hamza `ء`,
//!   Persian kaf `ک` to `ك`;
//! - maps Arabic-Indic and Persian digits to ASCII;
//! - lowercases other letters and collapses whitespace.
//!
//! Folding trades some precision for recall (`فِئَة` and `فِيهِ` share a key); ranking by exact
//! match first is the caller's job. The function is idempotent.

/// Normalizes `input` into a search key. See the module docs for the exact rules.
#[must_use]
pub fn normalize_arabic(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    let mut pending_space = false;
    for ch in input.chars() {
        match fold(ch) {
            Fold::Drop => {}
            Fold::Space => pending_space = true,
            Fold::Keep(c) => {
                if pending_space && !out.is_empty() {
                    out.push(' ');
                }
                pending_space = false;
                out.push(c);
            }
            Fold::KeepLower => {
                if pending_space && !out.is_empty() {
                    out.push(' ');
                }
                pending_space = false;
                out.extend(ch.to_lowercase());
            }
        }
    }
    out
}

/// Splits a query into normalized search tokens (letters and digits only).
#[must_use]
pub fn search_tokens(query: &str) -> Vec<String> {
    normalize_arabic(query)
        .split(|c: char| !c.is_alphanumeric())
        .filter(|t| !t.is_empty())
        .map(str::to_owned)
        .collect()
}

/// Whether `text` contains at least one Arabic-script letter. Used to route a query to the
/// Arabic index or to a translation index.
#[must_use]
pub fn contains_arabic(text: &str) -> bool {
    text.chars().any(|c| matches!(c, '\u{0620}'..='\u{064A}' | '\u{066E}'..='\u{06D3}' | '\u{06FA}'..='\u{06FF}' | '\u{0750}'..='\u{077F}'))
}

/// The words of `text` that a search for `query` matched, as UTF-16 offsets `(start, end)` into
/// `text` (end exclusive), so a UI can highlight them. Marks stay inside their word: the span of
/// a word covers its letters and every vowel mark that follows them.
///
/// A word matches when its normalized form equals a query token; with `prefix`, the last token
/// also matches the beginning of a word, mirroring search-as-you-type.
#[must_use]
pub fn match_spans(text: &str, query: &str, prefix: bool) -> Vec<(usize, usize)> {
    let tokens = search_tokens(query);
    let Some(last) = tokens.last() else {
        return Vec::new();
    };

    // One entry per normalized letter: (letter, UTF-16 start, UTF-16 end in `text`).
    let mut letters: Vec<(char, usize, usize)> = Vec::new();
    let mut offset = 0usize;
    for ch in text.chars() {
        let width = ch.len_utf16();
        match fold(ch) {
            Fold::Drop => {
                if let Some(prev) = letters.last_mut() {
                    prev.2 = offset + width;
                }
            }
            Fold::Space => letters.push((' ', offset, offset + width)),
            Fold::Keep(c) => letters.push((c, offset, offset + width)),
            Fold::KeepLower => {
                for lower in ch.to_lowercase() {
                    letters.push((lower, offset, offset + width));
                }
            }
        }
        offset += width;
    }

    let mut spans = Vec::new();
    let mut word = String::new();
    let mut span: Option<(usize, usize)> = None;
    let mut flush = |word: &mut String, span: &mut Option<(usize, usize)>| {
        if let Some(found) = span.take() {
            let hit = tokens.contains(word) || (prefix && word.starts_with(last.as_str()));
            if hit {
                spans.push(found);
            }
        }
        word.clear();
    };
    for &(letter, start, end) in &letters {
        if letter.is_alphanumeric() {
            word.push(letter);
            span = Some(span.map_or((start, end), |(first, _)| (first, end)));
        } else {
            flush(&mut word, &mut span);
        }
    }
    flush(&mut word, &mut span);
    spans
}

enum Fold {
    Drop,
    Space,
    Keep(char),
    KeepLower,
}

fn fold(c: char) -> Fold {
    match c {
        // Diacritics: fathatan..sukun, shadda, dagger alef, tatweel, honorific signs.
        '\u{064B}'..='\u{065F}' | '\u{0670}' | '\u{0640}' | '\u{0610}'..='\u{061A}' => Fold::Drop,
        // Quranic annotation marks (waqf signs, small letters, sajdah, hizb) and end-of-ayah.
        '\u{06D6}'..='\u{06DE}'
        | '\u{06DF}'..='\u{06E8}'
        | '\u{06EA}'..='\u{06ED}'
        | '\u{08D3}'..='\u{08FF}' => Fold::Drop,
        // Bidi and zero-width controls, BOM, word joiner.
        '\u{200B}'..='\u{200F}' | '\u{202A}'..='\u{202E}' | '\u{2060}' | '\u{FEFF}' => Fold::Drop,
        // Lone hamza.
        '\u{0621}' => Fold::Drop,
        // Alef variants.
        '\u{0622}' | '\u{0623}' | '\u{0625}' | '\u{0671}' | '\u{0672}' | '\u{0673}' => {
            Fold::Keep('\u{0627}')
        }
        // Alef maqsura, Persian yeh, hamza on yeh.
        '\u{0649}' | '\u{06CC}' | '\u{0626}' => Fold::Keep('\u{064A}'),
        // Ta marbuta.
        '\u{0629}' => Fold::Keep('\u{0647}'),
        // Hamza on waw.
        '\u{0624}' => Fold::Keep('\u{0648}'),
        // Persian kaf.
        '\u{06A9}' => Fold::Keep('\u{0643}'),
        // Arabic-Indic digits.
        '\u{0660}'..='\u{0669}' => digit(c, 0x0660),
        // Extended Arabic-Indic (Persian) digits.
        '\u{06F0}'..='\u{06F9}' => digit(c, 0x06F0),
        c if c.is_whitespace() => Fold::Space,
        _ => Fold::KeepLower,
    }
}

fn digit(c: char, zero: u32) -> Fold {
    char::from_digit(u32::from(c) - zero, 10).map_or(Fold::Drop, Fold::Keep)
}

#[cfg(test)]
mod tests {
    use super::*;
    use proptest::prelude::*;

    fn has_marks(s: &str) -> bool {
        s.chars()
            .any(|c| matches!(c, '\u{064B}'..='\u{065F}' | '\u{0670}' | '\u{0640}'))
    }

    #[test]
    fn match_spans_cover_whole_words_with_their_marks() {
        let text = "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ";
        let units: Vec<u16> = text.encode_utf16().collect();
        let word = |(a, b): (usize, usize)| String::from_utf16(&units[a..b]).unwrap();
        // Marks in the query are ignored; the whole word with its marks is covered.
        let spans = match_spans(text, "الله", false);
        assert_eq!(spans.len(), 1);
        assert_eq!(word(spans[0]), "ٱللَّهِ");
        // Prefix mode matches the start of the last word.
        let spans = match_spans(text, "الرح", true);
        assert_eq!(
            spans.iter().map(|s| word(*s)).collect::<Vec<_>>(),
            ["ٱلرَّحْمَٰنِ", "ٱلرَّحِيمِ"]
        );
        assert!(match_spans(text, "الرح", false).is_empty());
        assert!(match_spans(text, "", true).is_empty());
        assert!(match_spans(text, "zzz", true).is_empty());
    }

    #[test]
    fn basmala() {
        assert_eq!(
            normalize_arabic("بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ"),
            "بسم الله الرحمن الرحيم"
        );
    }

    #[test]
    fn folds_letters() {
        assert_eq!(normalize_arabic("إِنَّا أَعْطَيْنَٰكَ ٱلْكَوْثَرَ"), "انا اعطينك الكوثر");
        assert_eq!(normalize_arabic("مُوسَىٰ"), "موسي");
        assert_eq!(normalize_arabic("رَحْمَة"), "رحمه");
        assert_eq!(normalize_arabic("مُؤْمِن"), "مومن");
        assert_eq!(normalize_arabic("شَيْءٍ"), "شي");
        assert_eq!(normalize_arabic("کتاب"), "كتاب");
    }

    #[test]
    fn digits_and_space() {
        assert_eq!(normalize_arabic("  آية ٢٥٥ \n الكرسي  "), "ايه 255 الكرسي");
        assert_eq!(normalize_arabic("۱۲۳"), "123");
    }

    #[test]
    fn latin_is_lowercased_and_kept() {
        assert_eq!(normalize_arabic("Sahih Muslim 1"), "sahih muslim 1");
    }

    #[test]
    fn strips_quranic_marks_and_controls() {
        assert_eq!(normalize_arabic("ٱلْحَمْدُ لِلَّهِ ۞ \u{200F}رَبِّ"), "الحمد لله رب");
        // End of ayah sign and its number are separate: the sign goes, digits stay.
        assert_eq!(normalize_arabic("الرحيم \u{06DD}١"), "الرحيم 1");
    }

    #[test]
    fn tokens() {
        assert_eq!(
            search_tokens("آية الكرسي، ٢٥٥!"),
            vec!["ايه", "الكرسي", "255"]
        );
        assert!(search_tokens("  ، ").is_empty());
    }

    #[test]
    fn detects_arabic() {
        assert!(contains_arabic("hello مرحبا"));
        assert!(!contains_arabic("hello 123"));
    }

    proptest! {
        #[test]
        fn idempotent(s in "\\PC{0,60}") {
            let once = normalize_arabic(&s);
            prop_assert_eq!(normalize_arabic(&once), once);
        }

        #[test]
        fn never_keeps_marks(s in "[\u{0600}-\u{06FF}\u{0750}-\u{077F} ]{0,60}") {
            let out = normalize_arabic(&s);
            prop_assert!(!has_marks(&out));
            prop_assert!(!out.starts_with(' ') && !out.ends_with(' ') && !out.contains("  "));
        }
    }
}
