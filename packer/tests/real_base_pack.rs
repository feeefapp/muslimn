//! End to end on the real data: build the base pack from `data/raw`, open it as the app would, and
//! ask it real questions.
//!
//! The raw Tanzil text cannot be fetched by a script (its download page asks a person to accept the
//! terms), so when `data/raw` is empty this test says so and passes. Run `muslimn-packer fetch` and put
//! the text in `data/raw/tanzil-uthmani/` to enable it; see CONTRIBUTING.md.

#![allow(
    clippy::unwrap_used,
    clippy::expect_used,
    clippy::panic,
    clippy::indexing_slicing
)]
#![allow(clippy::print_stderr)]

use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::Instant;

use muslimn_pack::build::dev_signing_key;
use muslimn_pack::{Pack, SearchOptions, Verifier};

fn repo_root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .parent()
        .expect("packer lives one level below the repository root")
        .to_path_buf()
}

#[test]
fn real_base_pack_answers_real_questions() {
    let root = repo_root();
    if !root
        .join("data/raw/tanzil-uthmani/quran-uthmani.txt")
        .exists()
        || !root
            .join("data/raw/tanzil-metadata/quran-data.xml")
            .exists()
    {
        eprintln!("SKIPPED: raw Tanzil files are not in data/raw (see CONTRIBUTING.md)");
        return;
    }

    let out = tempfile::tempdir().unwrap();
    let status = Command::new(env!("CARGO_BIN_EXE_muslimn-packer"))
        .current_dir(&root)
        .args(["build-base", "--dev-key", "--out"])
        .arg(out.path())
        .status()
        .unwrap();
    assert!(status.success(), "build-base failed on the real data");

    let verifier = Verifier::new(vec![dev_signing_key().verifying_key()]);
    let pack = Pack::open(out.path(), &verifier).unwrap();
    assert_eq!(pack.manifest().counts["ayat"], 6236);

    // Lookup by reference.
    let kursi = pack.ayah(2, 255).unwrap();
    assert_eq!((kursi.juz, kursi.page), (3, 42));
    // Compared on letters only: the exact marks are pinned by the digest in sources.json.
    assert!(
        muslimn_core::text::normalize_arabic(&kursi.text)
            .starts_with("الله لا اله الا هو الحي القيوم")
    );
    assert_eq!(pack.ayah(1, 1).unwrap().ordinal, 1);
    assert_eq!(pack.ayah(114, 6).unwrap().ordinal, 6236);

    // The basmala is not part of the first ayah of surahs 2..=114 (except it is ayah 1 of al-Fatiha).
    let baqara_1 = pack.ayah(2, 1).unwrap();
    assert!(!baqara_1.text.contains("ٱللَّهِ ٱلرَّحْمَٰنِ"), "{}", baqara_1.text);
    for (surah, ayat) in [(95, 8), (97, 5)] {
        // The two surahs whose upstream basmala has a typo still split correctly.
        let first = pack.ayah(surah, 1).unwrap();
        assert!(!first.text.contains("ٱلرَّحْمَٰنِ"), "{surah}: {}", first.text);
        assert_eq!(pack.surah_ayat(surah).unwrap().len(), ayat);
    }

    // Prostration ayat: the 15 of the Hafs count, including the second one in al-Hajj and 41:38.
    let sajdas: Vec<(u16, u16)> = (1..=114)
        .flat_map(|s| pack.surah_ayat(s).unwrap())
        .filter(|a| a.sajdah.is_some())
        .map(|a| (a.surah, a.number))
        .collect();
    assert_eq!(sajdas.len(), 15, "{sajdas:?}");
    assert!(sajdas.contains(&(41, 38)));
    assert!(sajdas.contains(&(22, 77)));

    // Divisions.
    assert_eq!(
        pack.juz(30).unwrap().first().map(|a| (a.surah, a.number)),
        Some((78, 1))
    );
    assert_eq!(
        pack.page(604).unwrap().last().map(|a| (a.surah, a.number)),
        Some((114, 6))
    );

    // Search finds the right ayah with or without diacritics, and is fast.
    let options = SearchOptions::default();
    for query in ["الله لا إله إلا هو الحي القيوم", "ٱللَّهُ لَآ إِلَٰهَ إِلَّا هُوَ ٱلْحَىُّ"]
    {
        let hits = pack.search_quran(query, &options).unwrap();
        assert!(
            hits.iter().any(|h| (h.surah, h.number) == (2, 255)),
            "{query}: {hits:?}"
        );
    }
    let phrase = SearchOptions {
        phrase: true,
        ..SearchOptions::default()
    };
    let hits = pack
        .search_quran("لا إله إلا هو الحي القيوم", &phrase)
        .unwrap();
    let found: Vec<_> = hits.iter().map(|h| (h.surah, h.number)).collect();
    assert!(
        found.contains(&(2, 255)) && found.contains(&(3, 2)),
        "{found:?}"
    );

    // The Quran sample in design/specimen.html is typeset text, not a source of text: its letters must
    // still be exactly the pack's (marks and tatweel aside), so a wrong letter cannot hide in a demo.
    let specimen = std::fs::read_to_string(root.join("design/specimen.html")).unwrap();
    let specimen = muslimn_core::text::normalize_arabic(&specimen);
    let sample = (1..=7).map(|n| (1, n)).chain((1..=5).map(|n| (2, n)));
    for (surah, number) in sample {
        let ayah = pack.ayah(surah, number).unwrap();
        let letters = muslimn_core::text::normalize_arabic(&ayah.text);
        assert!(
            specimen.contains(&letters),
            "specimen.html does not contain {surah}:{number} ({letters}) as the pack has it"
        );
    }

    let started = Instant::now();
    for _ in 0..20 {
        pack.search_quran("الرحمن الرحيم", &options).unwrap();
    }
    let per_query = started.elapsed() / 20;
    eprintln!("search: {per_query:?} per query");
    assert!(
        per_query.as_millis() < 50,
        "search took {per_query:?} per query"
    );
}
