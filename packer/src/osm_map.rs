//! Pulls the main roads, the coastline and the place names out of an OpenStreetMap extract.

use std::collections::{HashMap, HashSet};
use std::path::Path;

use anyhow::{Context, Result, ensure};
use muslimn_pack::MapFeature;
use muslimn_pack::map::layer;
use osmpbf::{Element, ElementReader};

/// A polyline point closer than this to the last kept one is dropped (about 25 m).
const MIN_STEP_DEG: f64 = 0.000_25;

fn road_class(value: &str) -> Option<u8> {
    match value {
        "motorway" | "motorway_link" => Some(0),
        "trunk" | "trunk_link" => Some(1),
        "primary" | "primary_link" => Some(2),
        "secondary" | "secondary_link" => Some(3),
        _ => None,
    }
}

fn place_class(value: &str) -> Option<u8> {
    match value {
        "city" => Some(0),
        "town" => Some(1),
        "village" => Some(2),
        _ => None,
    }
}

/// `(layer, class)` of a way, if it belongs on the map.
fn way_kind<'a>(tags: impl Iterator<Item = (&'a str, &'a str)>) -> Option<(u8, u8)> {
    let mut found = None;
    for (k, v) in tags {
        match k {
            "highway" => {
                if let Some(c) = road_class(v) {
                    found = Some((layer::ROAD, c));
                }
            }
            "natural" if v == "coastline" => return Some((layer::COAST, 0)),
            _ => {}
        }
    }
    found
}

struct RawWay {
    kind: (u8, u8),
    refs: Vec<i64>,
}

fn place_of<'a>(
    tags: impl Iterator<Item = (&'a str, &'a str)> + Clone,
    lat: f64,
    lon: f64,
) -> Option<MapFeature> {
    let class = tags
        .clone()
        .find_map(|(k, v)| (k == "place").then(|| place_class(v)).flatten())?;
    let pick = |key: &str| {
        tags.clone()
            .find(|(k, v)| *k == key && !v.trim().is_empty())
            .map(|(_, v)| v.trim().to_owned())
    };
    let (name, name_ar, name_fr) = (pick("name"), pick("name:ar"), pick("name:fr"));
    if name.is_none() && name_ar.is_none() && name_fr.is_none() {
        return None;
    }
    Some(MapFeature {
        layer: layer::PLACE,
        class,
        name,
        name_ar,
        name_fr,
        points: vec![[lat, lon]],
    })
}

/// Drops points closer than [`MIN_STEP_DEG`] to the last kept one; always keeps both ends.
pub(crate) fn thin(points: &[[f64; 2]]) -> Vec<[f64; 2]> {
    let mut out: Vec<[f64; 2]> = Vec::with_capacity(points.len() / 2 + 2);
    for (i, p) in points.iter().enumerate() {
        let last = i + 1 == points.len();
        let far = out
            .last()
            .is_none_or(|q| (p[0] - q[0]).abs().max((p[1] - q[1]).abs()) >= MIN_STEP_DEG);
        if far || last {
            out.push(*p);
        }
    }
    out
}

/// Reads the map features of the extract.
pub(crate) fn read_map(path: &Path) -> Result<Vec<MapFeature>> {
    ensure!(path.exists(), "{} is missing", path.display());
    let mut ways: Vec<RawWay> = Vec::new();
    let mut features: Vec<MapFeature> = Vec::new();
    ElementReader::from_path(path)
        .with_context(|| format!("opening {}", path.display()))?
        .for_each(|e| match e {
            Element::Way(w) => {
                if let Some(kind) = way_kind(w.tags()) {
                    ways.push(RawWay {
                        kind,
                        refs: w.refs().collect(),
                    });
                }
            }
            Element::Node(n) => {
                if let Some(f) = place_of(n.tags(), n.lat(), n.lon()) {
                    features.push(f);
                }
            }
            Element::DenseNode(n) => {
                if let Some(f) = place_of(n.tags(), n.lat(), n.lon()) {
                    features.push(f);
                }
            }
            Element::Relation(_) => {}
        })?;
    let wanted: HashSet<i64> = ways.iter().flat_map(|w| w.refs.iter().copied()).collect();
    let mut coords: HashMap<i64, [f64; 2]> = HashMap::with_capacity(wanted.len());
    ElementReader::from_path(path)?.for_each(|e| match e {
        Element::Node(n) if wanted.contains(&n.id()) => {
            coords.insert(n.id(), [n.lat(), n.lon()]);
        }
        Element::DenseNode(n) if wanted.contains(&n.id()) => {
            coords.insert(n.id(), [n.lat(), n.lon()]);
        }
        _ => {}
    })?;
    for w in ways {
        let pts: Vec<[f64; 2]> = w
            .refs
            .iter()
            .filter_map(|id| coords.get(id).copied())
            .collect();
        let pts = thin(&pts);
        if pts.len() < 2 {
            continue;
        }
        features.push(MapFeature {
            layer: w.kind.0,
            class: w.kind.1,
            name: None,
            name_ar: None,
            name_fr: None,
            points: pts,
        });
    }
    Ok(features)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_main_roads_and_the_coast_are_kept() {
        let k = |v: &[(&'static str, &'static str)]| way_kind(v.iter().copied());
        assert_eq!(k(&[("highway", "motorway")]), Some((layer::ROAD, 0)));
        assert_eq!(k(&[("highway", "secondary_link")]), Some((layer::ROAD, 3)));
        assert_eq!(k(&[("highway", "residential")]), None);
        assert_eq!(k(&[("natural", "coastline")]), Some((layer::COAST, 0)));
        assert_eq!(k(&[("natural", "water")]), None);
    }

    #[test]
    fn places_need_a_name_and_a_known_kind() {
        let named = [("place", "town"), ("name", "Blida")];
        let f = place_of(named.iter().copied(), 36.47, 2.83).unwrap();
        assert_eq!((f.class, f.name.as_deref()), (1, Some("Blida")));
        assert!(place_of([("place", "town")].iter().copied(), 0.0, 0.0).is_none());
        assert!(
            place_of(
                [("place", "hamlet"), ("name", "x")].iter().copied(),
                0.0,
                0.0
            )
            .is_none()
        );
    }

    #[test]
    fn thinning_keeps_the_ends_and_drops_the_crowd() {
        let line: Vec<[f64; 2]> = (0..100)
            .map(|i| [36.0 + f64::from(i) * 0.00001, 3.0])
            .collect();
        let out = thin(&line);
        assert_eq!(out.first(), line.first());
        assert_eq!(out.last(), line.last());
        assert!(out.len() < 10, "{}", out.len());
    }
}
