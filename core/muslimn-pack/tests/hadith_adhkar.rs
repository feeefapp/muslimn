//! Hadith and adhkar packs: build, verify, open, read, search, and the ways they refuse.

#![allow(
    clippy::unwrap_used,
    clippy::expect_used,
    clippy::panic,
    clippy::indexing_slicing
)]

use std::collections::BTreeMap;

use muslimn_pack::build::{
    PackSpec, generate_signing_key, write_adhkar_pack, write_edition_pack, write_hadith_pack,
};
use muslimn_pack::{
    AdhkarItem, AdhkarSection, AdhkarSet, Entry, Hadith, HadithSource, Pack, PackKind,
    SearchOptions, Titles, Verifier,
};
use tempfile::TempDir;

fn spec(id: &str) -> PackSpec {
    PackSpec {
        id: id.into(),
        version: "2026.12.0".into(),
        language: Some("ar".into()),
        sources: Vec::new(),
        extra_meta: BTreeMap::new(),
    }
}

fn h(number: u32, text: &str) -> Hadith {
    Hadith {
        number,
        text: text.into(),
    }
}

#[test]
fn hadith_roundtrip_range_and_search() {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    let hadiths = vec![
        h(2, "حَدَّثَنَا عَبْدُ اللَّهِ قَالَ أَخْبَرَنَا مَالِكٌ"),
        h(1, "إِنَّمَا الْأَعْمَالُ بِالنِّيَّاتِ"),
        h(3, "الدِّينُ النَّصِيحَةُ"),
    ];
    let manifest = write_hadith_pack(&spec("hadith-test"), &hadiths, dir.path(), &key).unwrap();
    assert_eq!(manifest.kind, PackKind::Hadith);
    assert_eq!(manifest.counts["hadith"], 3);

    let pack = Pack::open(dir.path(), &Verifier::new(vec![key.verifying_key()])).unwrap();
    assert_eq!(pack.hadith(1).unwrap().unwrap().text, "إِنَّمَا الْأَعْمَالُ بِالنِّيَّاتِ");
    assert!(pack.hadith(4).unwrap().is_none());
    let range = pack.hadith_range(2, 10).unwrap();
    assert_eq!(range.iter().map(|x| x.number).collect::<Vec<_>>(), [2, 3]);

    // Vowel marks and alef forms are ignored when searching.
    let hits = pack
        .search_hadith("الاعمال بالنيات", &SearchOptions::default())
        .unwrap();
    assert_eq!(hits.len(), 1);
    assert_eq!(hits[0].hadith.number, 1);
    assert!(
        pack.search_hadith("   ", &SearchOptions::default())
            .unwrap()
            .is_empty()
    );
    // A hadith pack is not an edition or an adhkar pack.
    assert!(pack.edition_entry(1, 1).is_err());
    assert!(pack.adhkar_sections().is_err());
}

#[test]
fn hadith_refuses_bad_input() {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    let w = |hs: &[Hadith]| write_hadith_pack(&spec("hadith-bad"), hs, dir.path(), &key);
    assert!(w(&[]).is_err());
    assert!(w(&[h(1, "a"), h(1, "b")]).is_err());
    assert!(w(&[h(1, "  ")]).is_err());
    assert!(w(&[h(0, "a")]).is_err());
    // And an edition pack is not a hadith pack.
    let e = Entry {
        surah: 1,
        first_ayah: 1,
        last_ayah: 1,
        text: "x".into(),
        footnotes: None,
    };
    write_edition_pack(&spec("tr-x"), PackKind::Translation, &[e], dir.path(), &key).unwrap();
    let pack = Pack::open(dir.path(), &Verifier::new(vec![key.verifying_key()])).unwrap();
    assert!(pack.hadith(1).is_err());
}

fn titles(s: &str) -> Titles {
    Titles {
        ar: s.into(),
        en: s.into(),
        fr: s.into(),
    }
}

fn item(id: &str, section: &str, order: u32) -> AdhkarItem {
    AdhkarItem {
        id: id.into(),
        section: section.into(),
        order,
        count: 1,
        title: titles(id),
        note: None,
        quran: None,
        text: None,
        source: None,
        literal: false,
    }
}

fn counts() -> Vec<u16> {
    let mut c = vec![0u16; 114];
    c[1] = 286; // al-Baqara
    c
}

#[test]
fn adhkar_roundtrip_and_validation() {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    let mut kursi = item("kursi", "morning", 1);
    kursi.quran = Some([2, 255, 255]);
    let mut dua = item("dua", "morning", 2);
    dua.text = Some("اللَّهُمَّ".into());
    dua.source = Some(HadithSource {
        pack: "hadith-muslim".into(),
        number: 7,
    });
    dua.count = 3;
    dua.note = Some(titles("note"));
    let set = AdhkarSet {
        version: "2026.12.0".into(),
        sections: vec![
            AdhkarSection {
                id: "morning".into(),
                title: titles("Morning"),
            },
            AdhkarSection {
                id: "empty".into(),
                title: titles("Empty"),
            },
        ],
        items: vec![kursi.clone(), dua.clone()],
    };
    let manifest =
        write_adhkar_pack(&spec("adhkar-test"), &set, &counts(), dir.path(), &key).unwrap();
    assert_eq!(manifest.kind, PackKind::Adhkar);
    assert_eq!(
        (manifest.counts["sections"], manifest.counts["items"]),
        (2, 2)
    );

    let pack = Pack::open(dir.path(), &Verifier::new(vec![key.verifying_key()])).unwrap();
    let sections = pack.adhkar_sections().unwrap();
    assert_eq!(
        sections.iter().map(|s| s.id.as_str()).collect::<Vec<_>>(),
        ["morning", "empty"]
    );
    let items = pack.adhkar_items("morning").unwrap();
    assert_eq!(items.len(), 2);
    assert_eq!(items[0].quran, Some([2, 255, 255]));
    assert_eq!(items[1].count, 3);
    assert_eq!(items[1].source.as_ref().unwrap().number, 7);
    assert_eq!(items[1].note.as_ref().unwrap().en, "note");
    assert!(pack.adhkar_items("empty").unwrap().is_empty());

    let write = |items: Vec<AdhkarItem>| {
        let s = AdhkarSet {
            items,
            ..set.clone()
        };
        write_adhkar_pack(&spec("adhkar-bad"), &s, &counts(), dir.path(), &key)
    };
    let mut both = kursi.clone();
    both.text = Some("x".into());
    assert!(
        write(vec![both]).is_err(),
        "a Quran reference and a text together"
    );
    assert!(write(vec![item("none", "morning", 1)]).is_err(), "neither");
    let mut far = kursi.clone();
    far.quran = Some([2, 255, 300]);
    assert!(write(vec![far]).is_err(), "outside the surah");
    let mut lost = kursi.clone();
    lost.section = "nowhere".into();
    assert!(write(vec![lost]).is_err(), "unknown section");
    assert!(
        write(vec![kursi.clone(), kursi.clone()]).is_err(),
        "duplicate id"
    );
    let mut zero = kursi;
    zero.count = 0;
    assert!(write(vec![zero]).is_err(), "zero count");
}
