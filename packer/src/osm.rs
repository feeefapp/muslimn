//! Pulls the mosques out of an OpenStreetMap extract (`.osm.pbf`).

use std::collections::{HashMap, HashSet};
use std::path::Path;

use anyhow::{Context, Result, ensure};
use muslimn_pack::Mosque;
use osmpbf::{Element, ElementReader};

/// Whether a set of tags describes a mosque: a place of worship of the Muslim religion, or a
/// building mapped as a mosque.
fn is_mosque<'a>(tags: impl Iterator<Item = (&'a str, &'a str)>) -> bool {
    let (mut worship, mut muslim, mut building) = (false, false, false);
    for (k, v) in tags {
        match (k, v) {
            ("amenity", "place_of_worship") => worship = true,
            ("amenity", "mosque") | ("building", "mosque") => building = true,
            ("religion", "muslim") => muslim = true,
            _ => {}
        }
    }
    (worship && muslim) || building
}

struct Raw {
    osm: String,
    names: [Option<String>; 4], // name, ar, fr, en
    point: Option<(f64, f64)>,
    refs: Vec<i64>,
}

fn names<'a>(tags: impl Iterator<Item = (&'a str, &'a str)>) -> [Option<String>; 4] {
    let mut out: [Option<String>; 4] = [None, None, None, None];
    for (k, v) in tags {
        let slot = match k {
            "name" => 0,
            "name:ar" => 1,
            "name:fr" => 2,
            "name:en" => 3,
            _ => continue,
        };
        let v = v.trim();
        if !v.is_empty()
            && let Some(s) = out.get_mut(slot)
        {
            *s = Some(v.to_owned());
        }
    }
    out
}

/// Reads every mosque node and way. A way becomes the mean of its nodes' coordinates.
pub(crate) fn read_mosques(path: &Path) -> Result<Vec<Mosque>> {
    ensure!(path.exists(), "{} is missing", path.display());
    // Pass 1: the mosque nodes and ways (a way keeps its node ids).
    let mut raws: Vec<Raw> = Vec::new();
    ElementReader::from_path(path)
        .with_context(|| format!("opening {}", path.display()))?
        .for_each(|e| match e {
            Element::Node(n) if is_mosque(n.tags()) => raws.push(Raw {
                osm: format!("node/{}", n.id()),
                names: names(n.tags()),
                point: Some((n.lat(), n.lon())),
                refs: Vec::new(),
            }),
            Element::DenseNode(n) if is_mosque(n.tags()) => raws.push(Raw {
                osm: format!("node/{}", n.id()),
                names: names(n.tags()),
                point: Some((n.lat(), n.lon())),
                refs: Vec::new(),
            }),
            Element::Way(w) if is_mosque(w.tags()) => raws.push(Raw {
                osm: format!("way/{}", w.id()),
                names: names(w.tags()),
                point: None,
                refs: w.refs().collect(),
            }),
            _ => {}
        })?;
    // Pass 2: coordinates of only the nodes the mosque ways use.
    let wanted: HashSet<i64> = raws.iter().flat_map(|r| r.refs.iter().copied()).collect();
    let mut coords: HashMap<i64, (f64, f64)> = HashMap::with_capacity(wanted.len());
    if !wanted.is_empty() {
        ElementReader::from_path(path)?.for_each(|e| match e {
            Element::Node(n) if wanted.contains(&n.id()) => {
                coords.insert(n.id(), (n.lat(), n.lon()));
            }
            Element::DenseNode(n) if wanted.contains(&n.id()) => {
                coords.insert(n.id(), (n.lat(), n.lon()));
            }
            _ => {}
        })?;
    }
    let mut out = Vec::with_capacity(raws.len());
    for r in raws {
        let point = r.point.or_else(|| {
            let pts: Vec<(f64, f64)> = r
                .refs
                .iter()
                .filter_map(|id| coords.get(id).copied())
                .collect();
            (!pts.is_empty()).then(|| {
                let n = pts.len() as f64;
                (
                    pts.iter().map(|p| p.0).sum::<f64>() / n,
                    pts.iter().map(|p| p.1).sum::<f64>() / n,
                )
            })
        });
        let Some((lat, lon)) = point else { continue };
        let [name, name_ar, name_fr, name_en] = r.names;
        out.push(Mosque {
            osm: r.osm,
            lat,
            lon,
            name,
            name_ar,
            name_fr,
            name_en,
        });
    }
    Ok(dedupe(out))
}

/// A mosque mapped twice (the building and a node inside it, or two copies) counts once: two
/// features within 40 m that share a name, or that are both unnamed and within 15 m, are one.
/// The one with more names wins.
pub(crate) fn dedupe(mut mosques: Vec<Mosque>) -> Vec<Mosque> {
    let richness = |m: &Mosque| {
        [&m.name, &m.name_ar, &m.name_fr, &m.name_en]
            .iter()
            .filter(|n| n.is_some())
            .count()
    };
    mosques.sort_by(|a, b| {
        richness(b)
            .cmp(&richness(a))
            .then_with(|| a.osm.cmp(&b.osm))
    });
    let key = |m: &Mosque| {
        m.name
            .clone()
            .or_else(|| m.name_ar.clone())
            .unwrap_or_default()
            .to_lowercase()
    };
    let mut grid: HashMap<(i32, i32), Vec<usize>> = HashMap::new();
    let mut kept: Vec<Mosque> = Vec::new();
    for m in mosques {
        #[allow(clippy::cast_possible_truncation)] // coordinates times 100 are within i32
        let cell = (
            (m.lat * 100.0).floor() as i32,
            (m.lon * 100.0).floor() as i32,
        );
        let named = !key(&m).is_empty();
        let mut dup = false;
        'outer: for dy in -1..=1 {
            for dx in -1..=1 {
                for &i in grid.get(&(cell.0 + dy, cell.1 + dx)).into_iter().flatten() {
                    let Some(o) = kept.get(i) else { continue };
                    let d = metres(m.lat, m.lon, o.lat, o.lon);
                    let same_name = named && key(&m) == key(o);
                    if (same_name && d < 40.0) || (!named && d < 15.0) {
                        dup = true;
                        break 'outer;
                    }
                }
            }
        }
        if !dup {
            grid.entry(cell).or_default().push(kept.len());
            kept.push(m);
        }
    }
    kept.sort_by(|a, b| a.osm.cmp(&b.osm));
    kept
}

fn metres(lat1: f64, lon1: f64, lat2: f64, lon2: f64) -> f64 {
    let dy = (lat2 - lat1) * 111_320.0;
    let dx = (lon2 - lon1) * 111_320.0 * ((lat1 + lat2) / 2.0).to_radians().cos();
    dx.hypot(dy)
}

#[cfg(test)]
mod tests {
    use super::*;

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

    #[test]
    fn tags_decide_what_a_mosque_is() {
        let t = |v: &[(&'static str, &'static str)]| is_mosque(v.iter().copied());
        assert!(t(&[
            ("amenity", "place_of_worship"),
            ("religion", "muslim")
        ]));
        assert!(t(&[("building", "mosque")]));
        assert!(!t(&[
            ("amenity", "place_of_worship"),
            ("religion", "christian")
        ]));
        assert!(!t(&[("amenity", "place_of_worship")]));
    }

    #[test]
    fn duplicates_count_once() {
        let kept = dedupe(vec![
            m("way/1", 36.0, 3.0, Some("Masjid A")),
            m("node/2", 36.0001, 3.0001, Some("masjid a")), // same name, 14 m away
            m("node/3", 36.0003, 3.0, Some("Masjid B")),    // other name, 33 m away: kept
            m("node/4", 36.5, 3.5, None),
            m("node/5", 36.50005, 3.5, None), // unnamed, 5 m away
        ]);
        let ids: Vec<&str> = kept.iter().map(|x| x.osm.as_str()).collect();
        assert_eq!(ids, ["node/2", "node/3", "node/4"]);
    }
}
