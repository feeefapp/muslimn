//! Edition packs (translations and tafsir): build, verify, open, read, search, and the ways they refuse.

#![allow(
    clippy::unwrap_used,
    clippy::expect_used,
    clippy::panic,
    clippy::indexing_slicing
)]

use std::collections::BTreeMap;

use muslimn_pack::build::{PackSpec, generate_signing_key, write_edition_pack};
use muslimn_pack::{Entry, Error, Pack, PackKind, SearchOptions, Verifier};
use tempfile::TempDir;

fn entry(surah: u16, first: u16, last: u16, text: &str) -> Entry {
    Entry {
        surah,
        first_ayah: first,
        last_ayah: last,
        text: text.into(),
        footnotes: (first == 1).then(|| "note".to_owned()),
    }
}

fn spec(id: &str, language: &str) -> PackSpec {
    PackSpec {
        id: id.into(),
        version: "2026.12.0".into(),
        language: Some(language.into()),
        sources: Vec::new(),
        extra_meta: BTreeMap::from([("license_notice".into(), "credit".into())]),
    }
}

#[test]
fn translation_roundtrip_and_search() {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    let entries = vec![
        entry(
            1,
            1,
            1,
            "Au nom d'Allah, le Tout Miséricordieux, le Très Miséricordieux.",
        ),
        entry(1, 2, 2, "Louange à Allah, Seigneur de l'univers."),
        entry(112, 1, 1, "Dis : « Il est Allah, Unique."),
    ];
    let manifest = write_edition_pack(
        &spec("tr-fr-test", "fr"),
        PackKind::Translation,
        &entries,
        dir.path(),
        &key,
    )
    .unwrap();
    assert_eq!(manifest.counts["entries"], 3);
    assert_eq!(manifest.kind, PackKind::Translation);

    let verifier = Verifier::new(vec![key.verifying_key()]);
    let pack = Pack::open(dir.path(), &verifier).unwrap();
    let got = pack.edition_entry(1, 2).unwrap().unwrap();
    assert_eq!(got.text, "Louange à Allah, Seigneur de l'univers.");
    assert_eq!(
        pack.edition_entry(1, 1)
            .unwrap()
            .unwrap()
            .footnotes
            .as_deref(),
        Some("note")
    );
    assert!(pack.edition_entry(1, 3).unwrap().is_none());
    assert_eq!(pack.edition_surah(112).unwrap().len(), 1);
    assert_eq!(
        pack.meta("license_notice").unwrap().as_deref(),
        Some("credit")
    );

    let hits = pack
        .search_edition("seigneur", &SearchOptions::default())
        .unwrap();
    assert_eq!(hits.len(), 1);
    assert_eq!(hits[0].entry.number_range(), (2, 2));
    // Prefix and case folding.
    assert_eq!(
        pack.search_edition("MISERI", &SearchOptions::default())
            .unwrap()
            .len(),
        1
    );
    assert!(
        pack.search_edition("", &SearchOptions::default())
            .unwrap()
            .is_empty()
    );
    // A base-pack method on an edition is a clear error, not a crash.
    assert!(pack.ayah(1, 1).is_err());
}

#[test]
fn a_tafsir_entry_covers_a_range_of_ayat() {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    let entries = vec![
        entry(2, 1, 5, "الم: حروف مقطعة..."),
        entry(2, 6, 7, "إن الذين كفروا"),
    ];
    write_edition_pack(
        &spec("tafsir-ar-test", "ar"),
        PackKind::Tafsir,
        &entries,
        dir.path(),
        &key,
    )
    .unwrap();
    let pack = Pack::open(dir.path(), &Verifier::new(vec![key.verifying_key()])).unwrap();
    for n in 1..=5 {
        assert_eq!(pack.edition_entry(2, n).unwrap().unwrap().first_ayah, 1);
    }
    assert_eq!(pack.edition_entry(2, 7).unwrap().unwrap().first_ayah, 6);
    assert!(pack.edition_entry(2, 8).unwrap().is_none());
    // Arabic search ignores diacritics and alef forms.
    assert_eq!(
        pack.search_edition("الذين", &SearchOptions::default())
            .unwrap()
            .len(),
        1
    );
}

#[test]
fn bad_input_is_refused() {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    let s = spec("tr-bad", "en");
    assert!(matches!(
        write_edition_pack(&s, PackKind::Base, &[entry(1, 1, 1, "x")], dir.path(), &key),
        Err(Error::Invalid(_))
    ));
    assert!(matches!(
        write_edition_pack(&s, PackKind::Translation, &[], dir.path(), &key),
        Err(Error::Invalid(_))
    ));
    let overlap = [entry(1, 1, 3, "a"), entry(1, 3, 4, "b")];
    assert!(matches!(
        write_edition_pack(&s, PackKind::Tafsir, &overlap, dir.path(), &key),
        Err(Error::Invalid(_))
    ));
    assert!(matches!(
        write_edition_pack(
            &s,
            PackKind::Translation,
            &[entry(1, 1, 1, "  ")],
            dir.path(),
            &key
        ),
        Err(Error::Invalid(_))
    ));
}
