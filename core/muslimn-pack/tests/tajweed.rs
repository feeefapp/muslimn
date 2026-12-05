//! Tajweed pack: build, verify, open, read a surah, and the ways it refuses.

#![allow(
    clippy::unwrap_used,
    clippy::expect_used,
    clippy::panic,
    clippy::indexing_slicing
)]

use std::collections::BTreeMap;

use muslimn_pack::build::{PackSpec, generate_signing_key, write_tajweed_pack};
use muslimn_pack::{Error, Pack, TajweedSet, Verifier};
use tempfile::TempDir;

fn spec() -> PackSpec {
    PackSpec {
        id: "tajweed-test".into(),
        version: "2026.12.0".into(),
        language: Some("ar".into()),
        sources: Vec::new(),
        extra_meta: BTreeMap::new(),
    }
}

fn set() -> TajweedSet {
    TajweedSet {
        rules: vec!["madd_6".into(), "qalqalah".into(), "ghunnah".into()],
        ayat: BTreeMap::from([
            ("1:1".to_owned(), vec![[0, 5, 9], [2, 1, 3]]),
            ("1:3".to_owned(), vec![[1, 0, 2]]),
            ("2:1".to_owned(), vec![[1, 4, 6]]),
        ]),
    }
}

#[test]
fn a_surah_reads_back_with_its_rule_names() {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    let manifest = write_tajweed_pack(&spec(), &set(), "abc123", dir.path(), &key).unwrap();
    assert_eq!(manifest.counts["marks"], 4);
    assert_eq!(manifest.counts["rules"], 3);
    let pack = Pack::open(dir.path(), &Verifier::new(vec![key.verifying_key()])).unwrap();
    assert_eq!(pack.meta("text_sha256").unwrap().as_deref(), Some("abc123"));
    let one = pack.tajweed_surah(1).unwrap();
    assert_eq!(one.rules, ["madd_6", "qalqalah", "ghunnah"]);
    // Marks come ordered by position, ayah by ayah.
    assert_eq!(one.ayat[&1], vec![[2, 1, 3], [0, 5, 9]]);
    assert_eq!(one.ayat[&3], vec![[1, 0, 2]]);
    assert!(!one.ayat.contains_key(&2));
    assert!(pack.tajweed_surah(50).unwrap().ayat.is_empty());
    // Not a base-pack method.
    assert!(pack.ayah(1, 1).is_err());
}

#[test]
fn bad_input_is_refused() {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    let write = |s: &TajweedSet| write_tajweed_pack(&spec(), s, "x", dir.path(), &key);
    assert!(matches!(
        write(&TajweedSet::default()),
        Err(Error::Invalid(_))
    ));
    let mut unknown_rule = set();
    unknown_rule.ayat.insert("1:2".into(), vec![[9, 0, 1]]);
    assert!(matches!(write(&unknown_rule), Err(Error::Invalid(_))));
    let mut empty_range = set();
    empty_range.ayat.insert("1:2".into(), vec![[0, 4, 4]]);
    assert!(matches!(write(&empty_range), Err(Error::Invalid(_))));
    let mut bad_key = set();
    bad_key.ayat.insert("115:1".into(), vec![[0, 0, 1]]);
    assert!(matches!(write(&bad_key), Err(Error::Invalid(_))));
}
