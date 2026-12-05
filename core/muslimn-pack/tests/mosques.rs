//! Mosques pack: build, verify, open, nearest query, and the ways it refuses.

#![allow(
    clippy::unwrap_used,
    clippy::expect_used,
    clippy::panic,
    clippy::indexing_slicing
)]

use std::collections::BTreeMap;

use muslimn_pack::build::{PackSpec, generate_signing_key, write_edition_pack, write_mosques_pack};
use muslimn_pack::{Entry, Error, Mosque, Pack, PackKind, Verifier};
use tempfile::TempDir;

fn spec() -> PackSpec {
    PackSpec {
        id: "mosques-test".into(),
        version: "2026.12.0".into(),
        language: None,
        sources: Vec::new(),
        extra_meta: BTreeMap::new(),
    }
}

fn m(osm: &str, lat: f64, lon: f64, name: Option<&str>) -> Mosque {
    Mosque {
        osm: osm.into(),
        lat,
        lon,
        name: name.map(str::to_owned),
        name_ar: None,
        name_fr: None,
        name_en: None,
    }
}

fn open(mosques: &[Mosque]) -> (TempDir, Pack) {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    let manifest = write_mosques_pack(&spec(), mosques, dir.path(), &key).unwrap();
    assert_eq!(manifest.kind, PackKind::Mosques);
    assert_eq!(manifest.counts["mosques"], mosques.len() as u64);
    let pack = Pack::open(dir.path(), &Verifier::new(vec![key.verifying_key()])).unwrap();
    (dir, pack)
}

#[test]
fn nearest_first_with_distance_and_direction() {
    let (_dir, pack) = open(&[
        m("node/1", 36.7600, 3.0600, Some("Far")), // ~3.8 km north-west
        m("node/2", 36.7330, 3.0880, Some("Near")), // ~100 m north-east
        m("node/3", 36.7323, 3.1500, None),        // ~5.6 km east
        m("node/4", 35.0, 1.0, Some("Out of range")),
    ]);
    let got = pack.nearest_mosques(36.7323, 3.0875, 10, 25.0).unwrap();
    let ids: Vec<&str> = got.iter().map(|n| n.mosque.osm.as_str()).collect();
    assert_eq!(ids, ["node/2", "node/1", "node/3"]);
    assert!(got[0].distance_m < 200.0, "{}", got[0].distance_m);
    assert!(
        (got[2].bearing_deg - 90.0).abs() < 2.0,
        "{}",
        got[2].bearing_deg
    );
    assert!(got.windows(2).all(|w| w[0].distance_m <= w[1].distance_m));
    // The limit cuts the list, the range cuts it too.
    assert_eq!(
        pack.nearest_mosques(36.7323, 3.0875, 1, 25.0)
            .unwrap()
            .len(),
        1
    );
    assert_eq!(
        pack.nearest_mosques(36.7323, 3.0875, 10, 1.0)
            .unwrap()
            .len(),
        1
    );
}

#[test]
fn a_mosque_across_a_cell_edge_is_not_missed() {
    // Longitude cells are narrower than latitude cells: the closest mosque sits two cells east
    // (about 17 km) while a farther one sits one cell north-ish (about 19 km).
    let (_dir, pack) = open(&[
        m("node/east", 36.0, 3.1999, Some("east")),
        m("node/north", 36.1700, 3.0, Some("north")),
    ]);
    let got = pack.nearest_mosques(36.0, 3.0, 1, 40.0).unwrap();
    assert_eq!(got[0].mosque.osm, "node/east");
}

#[test]
fn bad_input_is_refused() {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    assert!(matches!(
        write_mosques_pack(&spec(), &[], dir.path(), &key),
        Err(Error::Invalid(_))
    ));
    assert!(matches!(
        write_mosques_pack(&spec(), &[m("node/9", 95.0, 0.0, None)], dir.path(), &key),
        Err(Error::Invalid(_))
    ));
    let (_d, pack) = open(&[m("node/1", 36.0, 3.0, None)]);
    assert!(pack.nearest_mosques(91.0, 0.0, 5, 10.0).is_err());
    // Another kind of pack answers with a clear error, not a crash.
    let other = TempDir::new().unwrap();
    write_edition_pack(
        &PackSpec {
            id: "tr-x".into(),
            language: Some("en".into()),
            ..spec()
        },
        PackKind::Translation,
        &[Entry {
            surah: 1,
            first_ayah: 1,
            last_ayah: 1,
            text: "x".into(),
            footnotes: None,
        }],
        other.path(),
        &key,
    )
    .unwrap();
    let edition = Pack::open(other.path(), &Verifier::new(vec![key.verifying_key()])).unwrap();
    assert!(edition.nearest_mosques(36.0, 3.0, 5, 10.0).is_err());
}
