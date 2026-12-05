# Mosques (plan H1)

A signed `mosques` pack (`mosques-dz`) built from OpenStreetMap, with an offline "nearest mosques" list in the Library tab.

- **Source**: Geofabrik daily Algeria extract (`algeria-latest.osm.pbf`, 302 MB, sha256 pinned in `data/sources.json`, never committed). Licence ODbL 1.0; the credit is in the pack manifest and in About.
- **What counts**: `amenity=place_of_worship` + `religion=muslim`, or `building=mosque` / `amenity=mosque`, as node or way. A way becomes the mean of its nodes.
- **Names**: `name`, `name:ar`, `name:fr`, `name:en`; the list shows the one in the app language, else any, else "Mosque".
- **Duplicates**: a building and a node inside it, or two copies, count once (same name within 40 m, or both unnamed within 15 m; the record with more names wins).
- **Result (2026-12-04 extract)**: 7,995 mosques, 4,163 named; 786 KB database, 311 KB download. Queries run in under 50 ms (tested in `app/test/screenshots/level18_test.dart`).
- **Query**: 0.1° grid index, ring search that stops when no farther ring can hold a closer mosque. A ring's guaranteed distance uses the narrower longitude cell (`cos(lat)`), covered by a test.
- **Point**: the city chosen in Settings, not GPS. No location permission, nothing leaves the device. The screen says so.
- **Build**: `make mosques` (needs the pbf in `data/raw/mosques-osm-geofabrik-algeria/`), then `make app-pack` bundles it. Rebuild the pack when the extract is refreshed; update the pinned sha256 first.
- **Not done**: no map (H2), no opening hours, no "open in maps" link, no GPS mode, Algeria only.
