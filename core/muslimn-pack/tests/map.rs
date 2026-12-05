//! Map pack: build, verify, open, box query with zoom filtering, and the ways it refuses.

#![allow(
    clippy::unwrap_used,
    clippy::expect_used,
    clippy::panic,
    clippy::indexing_slicing
)]

use std::collections::BTreeMap;

use muslimn_pack::build::{PackSpec, generate_signing_key, write_map_pack};
use muslimn_pack::map::layer;
use muslimn_pack::{Error, MapFeature, Pack, Verifier};
use tempfile::TempDir;

fn spec() -> PackSpec {
    PackSpec {
        id: "map-test".into(),
        version: "2026.12.0".into(),
        language: None,
        sources: Vec::new(),
        extra_meta: BTreeMap::new(),
    }
}

fn road(class: u8, points: &[[f64; 2]]) -> MapFeature {
    MapFeature {
        layer: layer::ROAD,
        class,
        name: None,
        name_ar: None,
        name_fr: None,
        points: points.to_vec(),
    }
}

fn place(class: u8, name: &str, lat: f64, lon: f64) -> MapFeature {
    MapFeature {
        layer: layer::PLACE,
        class,
        name: Some(name.into()),
        name_ar: None,
        name_fr: None,
        points: vec![[lat, lon]],
    }
}

fn open(features: &[MapFeature]) -> (TempDir, Pack) {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    let manifest = write_map_pack(&spec(), features, dir.path(), &key).unwrap();
    assert_eq!(manifest.counts["features"], features.len() as u64);
    let pack = Pack::open(dir.path(), &Verifier::new(vec![key.verifying_key()])).unwrap();
    (dir, pack)
}

#[test]
fn a_box_returns_what_touches_it_and_zoom_thins_it() {
    let (_dir, pack) = open(&[
        // Crosses four 0.5-degree cells but is one feature.
        road(0, &[[35.9, 2.9], [36.6, 3.6]]),
        road(3, &[[36.2, 3.1], [36.3, 3.2]]),
        road(0, &[[30.0, 0.0], [30.5, 0.5]]), // far away
        place(0, "Algiers", 36.75, 3.05),
        place(2, "Hamlet", 36.2, 3.15),
    ]);
    let all = pack.map_features((36.0, 3.0, 37.0, 3.5), 3, 2).unwrap();
    assert_eq!(all.len(), 4, "{all:?}");
    assert_eq!(all.iter().filter(|f| f.layer == layer::ROAD).count(), 2);
    // Zoomed out: only motorways and cities.
    let few = pack.map_features((36.0, 3.0, 37.0, 3.5), 0, 0).unwrap();
    assert_eq!(few.len(), 2, "{few:?}");
    // Points survive the round trip at 1e-5 degrees.
    let p = &few.iter().find(|f| f.layer == layer::ROAD).unwrap().points;
    assert!((p[0][0] - 35.9).abs() < 1e-5 && (p[1][1] - 3.6).abs() < 1e-5);
    // An empty corner is an empty answer.
    assert!(
        pack.map_features((10.0, 10.0, 11.0, 11.0), 3, 2)
            .unwrap()
            .is_empty()
    );
}

#[test]
fn bad_input_is_refused() {
    let dir = TempDir::new().unwrap();
    let key = generate_signing_key().unwrap();
    assert!(matches!(
        write_map_pack(&spec(), &[], dir.path(), &key),
        Err(Error::Invalid(_))
    ));
    assert!(matches!(
        write_map_pack(&spec(), &[road(0, &[])], dir.path(), &key),
        Err(Error::Invalid(_))
    ));
    assert!(matches!(
        write_map_pack(&spec(), &[place(0, "x", 95.0, 0.0)], dir.path(), &key),
        Err(Error::Invalid(_))
    ));
    let (_d, pack) = open(&[place(0, "A", 1.0, 1.0)]);
    assert!(pack.map_features((2.0, 0.0, 1.0, 1.0), 3, 2).is_err());
    assert!(pack.map_features((0.0, 0.0, 91.0, 1.0), 3, 2).is_err());
}
