//! Build → verify → open → query → install, plus every way a pack can be tampered with.

#![allow(
    clippy::unwrap_used,
    clippy::expect_used,
    clippy::panic,
    clippy::indexing_slicing
)]

use std::path::Path;

use ed25519_dalek::{Signer, SigningKey};
use muslimn_pack::build::{PackSpec, generate_signing_key, write_base_pack};
use muslimn_pack::manifest::{FileInfo, MANIFEST_FORMAT, Manifest, PackKind};
use muslimn_pack::verify::{SignatureFile, key_id, sha256_hex};
use muslimn_pack::{Ayah, Error, Pack, Place, SearchOptions, Surah, Verifier, install};
use tempfile::TempDir;

fn surah(id: u16, name_ar: &str, translit: &str, meaning: &str, count: u16, order: u16) -> Surah {
    Surah {
        id,
        name_ar: name_ar.into(),
        name_translit: translit.into(),
        name_meaning: meaning.into(),
        place: if id == 1 {
            Place::Meccan
        } else {
            Place::Medinan
        },
        revelation_order: order,
        ayah_count: count,
    }
}

fn ayah(surah: u16, number: u16, ordinal: u16, page: u16, juz: u8, text: &str) -> Ayah {
    Ayah {
        surah,
        number,
        ordinal,
        juz,
        hizb_quarter: 1,
        page,
        sajdah: None,
        text: text.into(),
    }
}

/// A miniature Quran: al-Fatiha, al-Ikhlas and the first ayah of al-Baqarah.
fn fixture() -> (Vec<Surah>, Vec<Ayah>) {
    let surahs = vec![
        surah(1, "الفاتحة", "Al-Fatihah", "The Opening", 7, 5),
        surah(2, "البقرة", "Al-Baqarah", "The Cow", 286, 87),
        surah(112, "الإخلاص", "Al-Ikhlas", "Sincerity", 4, 22),
    ];
    let ayat = vec![
        ayah(1, 1, 1, 1, 1, "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ"),
        ayah(1, 2, 2, 1, 1, "ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ"),
        ayah(1, 3, 3, 1, 1, "ٱلرَّحْمَٰنِ ٱلرَّحِيمِ"),
        ayah(2, 1, 8, 2, 1, "الٓمٓ"),
        ayah(112, 1, 6222, 604, 30, "قُلْ هُوَ ٱللَّهُ أَحَدٌ"),
        ayah(112, 2, 6223, 604, 30, "ٱللَّهُ ٱلصَّمَدُ"),
    ];
    (surahs, ayat)
}

fn spec(version: &str) -> PackSpec {
    PackSpec {
        id: "base".into(),
        version: version.into(),
        language: Some("ar".into()),
        sources: vec![],
        extra_meta: [("basmala".to_owned(), "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ".to_owned())].into(),
    }
}

fn build(dir: &Path, key: &SigningKey, version: &str) -> Manifest {
    let (surahs, ayat) = fixture();
    write_base_pack(&spec(version), &surahs, &ayat, dir, key).unwrap()
}

fn trust(key: &SigningKey) -> Verifier {
    Verifier::new(vec![key.verifying_key()])
}

#[test]
fn build_open_and_query() {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    let manifest = build(dir.path(), &key, "2026.12.1");
    assert_eq!(manifest.counts["ayat"], 6);

    let pack = Pack::open(dir.path(), &trust(&key)).unwrap();
    assert_eq!(pack.manifest().version, "2026.12.1");
    assert_eq!(pack.manifest().kind, PackKind::Base);

    let surahs = pack.surahs().unwrap();
    assert_eq!(surahs.len(), 3);
    assert_eq!(surahs[0].name_translit, "Al-Fatihah");
    assert_eq!(surahs[0].place, Place::Meccan);

    // Text comes back byte for byte.
    let basmala = pack.ayah(1, 1).unwrap();
    assert_eq!(basmala.text, "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ");
    assert_eq!((basmala.ordinal, basmala.page, basmala.juz), (1, 1, 1));

    assert_eq!(pack.range(1, 1, 3).unwrap().len(), 3);
    assert_eq!(pack.surah_ayat(112).unwrap().len(), 2);
    assert_eq!(pack.page(604).unwrap().len(), 2);
    assert_eq!(pack.juz(30).unwrap()[0].surah, 112);

    let by_ref = pack
        .resolve(&muslimn_pack::quran::AyahRange::parse("quran:1:2-3").unwrap())
        .unwrap();
    assert_eq!(
        by_ref.iter().map(|a| a.number).collect::<Vec<_>>(),
        vec![2, 3]
    );

    assert!(matches!(pack.ayah(1, 8), Err(Error::NotFound(_))));
    assert!(matches!(pack.range(1, 5, 9), Err(Error::NotFound(_))));
    assert!(matches!(
        pack.range(1, 3, 2),
        Err(Error::InvalidArgument(_))
    ));
    assert!(matches!(pack.surah_ayat(50), Err(Error::NotFound(_))));
    assert!(matches!(pack.page(300), Err(Error::NotFound(_))));
}

#[test]
fn search_ignores_diacritics_and_alef_forms() {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    build(dir.path(), &key, "2026.12.1");
    let pack = Pack::open(dir.path(), &trust(&key)).unwrap();
    let opts = SearchOptions::default();

    // Plain letters find the vowelled text.
    let hits = pack.search_quran("الرحمن الرحيم", &opts).unwrap();
    let found: Vec<_> = hits.iter().map(|h| (h.surah, h.number)).collect();
    assert!(
        found.contains(&(1, 1)) && found.contains(&(1, 3)),
        "{found:?}"
    );

    // Prefix: as-you-type.
    assert!(!pack.search_quran("الرح", &opts).unwrap().is_empty());
    let no_prefix = SearchOptions {
        prefix: false,
        ..opts
    };
    assert!(pack.search_quran("الرح", &no_prefix).unwrap().is_empty());

    // Wasl alef (ٱ) and plain alef are the same key.
    assert_eq!(pack.search_quran("الله احد", &opts).unwrap()[0].number, 1);

    // Phrase: order matters.
    let phrase = SearchOptions {
        phrase: true,
        prefix: false,
        ..opts
    };
    assert_eq!(
        pack.search_quran("الرحمن الرحيم", &phrase).unwrap().len(),
        2
    );
    assert!(
        pack.search_quran("الرحيم الرحمن", &phrase)
            .unwrap()
            .is_empty()
    );

    // Odd input never errors.
    for q in ["", "   ", "،؟!", "\"", "a\" OR \"b", "NEAR(", "*", "-"] {
        assert!(pack.search_quran(q, &opts).is_ok(), "{q:?}");
    }
    // Limit is honoured.
    let one = SearchOptions { limit: 1, ..opts };
    assert_eq!(pack.search_quran("الله", &one).unwrap().len(), 1);
}

#[test]
fn builds_are_reproducible() {
    let key = generate_signing_key().unwrap();
    let (a, b) = (TempDir::new().unwrap(), TempDir::new().unwrap());
    let ma = build(a.path(), &key, "2026.12.1");
    let mb = build(b.path(), &key, "2026.12.1");
    assert_eq!(
        ma.database, mb.database,
        "database bytes differ between builds"
    );
    assert_eq!(
        ma.download, mb.download,
        "download bytes differ between builds"
    );
    assert_eq!(
        std::fs::read(a.path().join("manifest.json")).unwrap(),
        std::fs::read(b.path().join("manifest.json")).unwrap()
    );
}

#[test]
fn tampered_manifest_is_rejected() {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    build(dir.path(), &key, "2026.12.1");
    let path = dir.path().join("manifest.json");
    let text = std::fs::read_to_string(&path)
        .unwrap()
        .replace("2026.12.1", "2026.12.2");
    std::fs::write(&path, text).unwrap();
    assert!(matches!(
        Pack::open(dir.path(), &trust(&key)),
        Err(Error::BadSignature { .. })
    ));
}

#[test]
fn pack_signed_by_an_untrusted_key_is_rejected() {
    let dir = TempDir::new().unwrap();
    let (real, attacker) = (
        generate_signing_key().unwrap(),
        generate_signing_key().unwrap(),
    );
    build(dir.path(), &attacker, "2026.12.1");
    assert!(matches!(
        Pack::open(dir.path(), &trust(&real)),
        Err(Error::BadSignature { .. })
    ));
    assert!(matches!(
        Pack::open(dir.path(), &Verifier::default()),
        Err(Error::BadSignature { .. })
    ));
}

#[test]
fn tampered_database_is_rejected() {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    build(dir.path(), &key, "2026.12.1");
    let db = dir.path().join("base.db");

    // Same size, one flipped byte: only the full hash catches it.
    let mut bytes = std::fs::read(&db).unwrap();
    let last = bytes.len() - 1;
    bytes[last] ^= 0xFF;
    std::fs::write(&db, &bytes).unwrap();
    assert!(matches!(
        Pack::open(dir.path(), &trust(&key)),
        Err(Error::HashMismatch { .. })
    ));

    // Different size: both open modes catch it.
    bytes.push(0);
    std::fs::write(&db, &bytes).unwrap();
    assert!(matches!(
        Pack::open(dir.path(), &trust(&key)),
        Err(Error::Invalid(_))
    ));
    assert!(matches!(
        Pack::open_quick(dir.path(), &trust(&key)),
        Err(Error::Invalid(_))
    ));
}

#[test]
fn missing_files_are_io_errors() {
    let dir = TempDir::new().unwrap();
    assert!(matches!(
        Pack::open(dir.path(), &Verifier::default()),
        Err(Error::Io { .. })
    ));
}

#[test]
fn install_verifies_and_replaces_atomically() {
    let (out, root) = (TempDir::new().unwrap(), TempDir::new().unwrap());
    let key = generate_signing_key().unwrap();
    build(out.path(), &key, "2026.12.1");
    let manifest = std::fs::read(out.path().join("manifest.json")).unwrap();
    let sig = std::fs::read(out.path().join("manifest.sig")).unwrap();

    let installed = install::install(
        &out.path().join("base.db.zst"),
        &manifest,
        &sig,
        root.path(),
        &trust(&key),
    )
    .unwrap();
    assert_eq!(
        Pack::open(&installed, &trust(&key))
            .unwrap()
            .manifest()
            .version,
        "2026.12.1"
    );

    // A newer version replaces it; no staging or old directories linger.
    let out2 = TempDir::new().unwrap();
    build(out2.path(), &key, "2026.12.2");
    let manifest2 = std::fs::read(out2.path().join("manifest.json")).unwrap();
    let sig2 = std::fs::read(out2.path().join("manifest.sig")).unwrap();
    let installed2 = install::install(
        &out2.path().join("base.db.zst"),
        &manifest2,
        &sig2,
        root.path(),
        &trust(&key),
    )
    .unwrap();
    assert_eq!(installed, installed2);
    assert_eq!(
        Pack::open(&installed2, &trust(&key))
            .unwrap()
            .manifest()
            .version,
        "2026.12.2"
    );
    let leftovers: Vec<_> = std::fs::read_dir(root.path())
        .unwrap()
        .map(|e| e.unwrap().file_name())
        .collect();
    assert_eq!(leftovers.len(), 1, "{leftovers:?}");
}

#[test]
fn install_refuses_to_downgrade_unless_told_to() {
    let root = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    let read = |dir: &Path| {
        (
            dir.join("base.db.zst"),
            std::fs::read(dir.join("manifest.json")).unwrap(),
            std::fs::read(dir.join("manifest.sig")).unwrap(),
        )
    };
    let (new_dir, old_dir) = (TempDir::new().unwrap(), TempDir::new().unwrap());
    build(new_dir.path(), &key, "2026.12.2");
    build(old_dir.path(), &key, "2026.12.1");
    let (zst, m, s) = read(new_dir.path());
    let installed = install::install(&zst, &m, &s, root.path(), &trust(&key)).unwrap();
    // The same version reinstalls (repair).
    install::install(&zst, &m, &s, root.path(), &trust(&key)).unwrap();

    // A validly signed older pack is refused and the installed one is untouched.
    let (zst, m, s) = read(old_dir.path());
    let err = install::install(&zst, &m, &s, root.path(), &trust(&key)).unwrap_err();
    assert!(matches!(err, Error::Downgrade { .. }), "{err}");
    assert_eq!(
        Pack::open(&installed, &trust(&key))
            .unwrap()
            .manifest()
            .version,
        "2026.12.2"
    );

    // An explicit rollback is allowed.
    install::install_with(
        &zst,
        &m,
        &s,
        root.path(),
        &trust(&key),
        install::Downgrade::Allow,
    )
    .unwrap();
    assert_eq!(
        Pack::open(&installed, &trust(&key))
            .unwrap()
            .manifest()
            .version,
        "2026.12.1"
    );
}

#[test]
fn versions_order_numerically_and_must_be_well_formed() {
    let mut m = build_manifest_for_versions();
    let key = |v: &str, m: &mut Manifest| {
        m.version = v.into();
        m.version_key()
    };
    assert!(key("2026.12.9", &mut m).unwrap() < key("2026.12.10", &mut m).unwrap());
    assert!(key("2026.9.1", &mut m).unwrap() < key("2026.10.1", &mut m).unwrap());
    for bad in [
        "",
        "1",
        "2026.12",
        "2026.12.1.1",
        "2026.x.1",
        "2026..1",
        "-1.2.3",
    ] {
        assert!(key(bad, &mut m).is_err(), "{bad:?} should be rejected");
    }
}

fn build_manifest_for_versions() -> Manifest {
    let dir = TempDir::new().unwrap();
    build(dir.path(), &generate_signing_key().unwrap(), "2026.12.1")
}

#[test]
fn install_rejects_a_corrupt_download_and_keeps_the_old_pack() {
    let (out, root) = (TempDir::new().unwrap(), TempDir::new().unwrap());
    let key = generate_signing_key().unwrap();
    build(out.path(), &key, "2026.12.1");
    let manifest = std::fs::read(out.path().join("manifest.json")).unwrap();
    let sig = std::fs::read(out.path().join("manifest.sig")).unwrap();
    let zst = out.path().join("base.db.zst");
    let good = install::install(&zst, &manifest, &sig, root.path(), &trust(&key)).unwrap();

    // Corrupt the download and try to install it again.
    let mut bytes = std::fs::read(&zst).unwrap();
    bytes[20] ^= 0x01;
    std::fs::write(&zst, bytes).unwrap();
    let err = install::install(&zst, &manifest, &sig, root.path(), &trust(&key)).unwrap_err();
    assert!(
        matches!(
            err,
            Error::HashMismatch {
                what: "download",
                ..
            }
        ),
        "{err}"
    );
    assert_eq!(
        Pack::open(&good, &trust(&key)).unwrap().manifest().version,
        "2026.12.1"
    );
    assert!(
        std::fs::read_dir(root.path()).unwrap().all(|e| !e
            .unwrap()
            .file_name()
            .to_string_lossy()
            .starts_with('.'))
    );
}

#[test]
fn install_refuses_a_download_that_expands_past_the_signed_size() {
    let (dir, root) = (TempDir::new().unwrap(), TempDir::new().unwrap());
    let key: SigningKey = generate_signing_key().unwrap();

    // A validly signed manifest that claims a small database, with a download that decompresses to a lot.
    let huge = vec![7u8; 5 * 1024 * 1024];
    let compressed = zstd::stream::encode_all(&huge[..], 3).unwrap();
    let zst = dir.path().join("base.db.zst");
    std::fs::write(&zst, &compressed).unwrap();
    let manifest = Manifest {
        format: MANIFEST_FORMAT,
        id: "base".into(),
        kind: PackKind::Base,
        version: "2026.12.1".into(),
        schema: 1,
        language: None,
        database: FileInfo {
            name: "base.db".into(),
            size: 1024,
            sha256: sha256_hex(&huge),
        },
        download: Some(FileInfo {
            name: "base.db.zst".into(),
            size: compressed.len() as u64,
            sha256: sha256_hex(&compressed),
        }),
        counts: Default::default(),
        sources: vec![],
    };
    let bytes = manifest.to_bytes().unwrap();
    let sig = SignatureFile {
        alg: "ed25519".into(),
        key_id: key_id(&key.verifying_key()),
        signature: hex::encode(key.sign(&bytes).to_bytes()),
    }
    .to_bytes()
    .unwrap();

    let err = install::install(&zst, &bytes, &sig, root.path(), &trust(&key)).unwrap_err();
    assert!(
        matches!(err, Error::Invalid(ref m) if m.contains("expands")),
        "{err}"
    );
}

#[test]
fn manifest_rejects_bad_ids_and_formats() {
    let key = generate_signing_key().unwrap();
    let dir = TempDir::new().unwrap();
    let m = build(dir.path(), &key, "2026.12.1");
    for bad_id in ["../etc", "Base", "", "a b", "a/b"] {
        let bytes = Manifest {
            id: bad_id.into(),
            ..m.clone()
        }
        .to_bytes()
        .unwrap();
        assert!(
            matches!(Manifest::from_bytes(&bytes), Err(Error::Invalid(_))),
            "{bad_id:?}"
        );
    }
    let bytes = Manifest { format: 99, ..m }.to_bytes().unwrap();
    assert!(matches!(
        Manifest::from_bytes(&bytes),
        Err(Error::Invalid(_))
    ));
}
