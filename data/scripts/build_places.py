#!/usr/bin/env python3
"""Builds app/assets/places.json, the offline city list behind the place picker.

Source: GeoNames (https://www.geonames.org), licensed CC BY 4.0. Inputs, all from
https://download.geonames.org/export/dump/ :

    cities15000.txt        cities with 15,000 inhabitants or more
    alternateNamesV2.txt   names per language
    countryInfo.txt        country codes and names

Optional fourth input: `wikidata-ar.tsv` from `fetch_wikidata_ar.py` (Wikidata, CC0), used for the
Arabic name only where GeoNames has none.

Selection: every city of 100,000 inhabitants or more, every capital, and every city in Algeria
(the first users). Names come in Arabic, French and English: the preferred name of that language
when GeoNames has one, otherwise its first, otherwise English.

Run (the inputs are third-party data, so isolated mode keeps them from shadowing imports):

    python3 -I data/scripts/build_places.py --cities DIR/cities15000.txt \\
        --alt DIR/alternateNamesV2.txt --countries DIR/countryInfo.txt \\
        --wikidata-ar data/raw/wikidata-ar.tsv --out app/assets/places.json
"""

import argparse
import json
from pathlib import Path

LANGS = ("ar", "fr", "en")
MIN_POPULATION = 100_000
ALWAYS_COUNTRY = "DZ"


def read_tsv(path):
    with open(path, encoding="utf-8") as handle:
        for line in handle:
            if line.startswith("#") or not line.strip():
                continue
            yield line.rstrip("\n").split("\t")


def pick(names):
    """Preferred name first, then the first one seen."""
    preferred = [n for n, is_pref in names if is_pref]
    if preferred:
        return preferred[0]
    return names[0][0] if names else None


def load_names(path, wanted_ids):
    """geonameid -> lang -> [(name, is_preferred)], for the ids we keep."""
    found = {}
    for row in read_tsv(path):
        if len(row) < 5:
            continue
        geoname_id, lang, name = row[1], row[2], row[3]
        if lang not in LANGS or geoname_id not in wanted_ids:
            continue
        # Skip historic and colloquial forms.
        if (len(row) > 7 and row[7] == "1") or (len(row) > 6 and row[6] == "1"):
            continue
        is_pref = len(row) > 4 and row[4] == "1"
        found.setdefault(geoname_id, {}).setdefault(lang, []).append((name, is_pref))
    return found


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cities", required=True)
    ap.add_argument("--alt", required=True)
    ap.add_argument("--countries", required=True)
    ap.add_argument("--wikidata-ar", help="geonameid<TAB>Arabic label, fallback for missing names")
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    countries = {}
    country_ids = {}
    for row in read_tsv(args.countries):
        code, name, geoname_id = row[0], row[4], row[16]
        countries[code] = {"en": name}
        country_ids[geoname_id] = code

    cities = []
    for row in read_tsv(args.cities):
        geoname_id, name, ascii_name = row[0], row[1], row[2]
        lat, lon, feature_code, cc = float(row[4]), float(row[5]), row[7], row[8]
        population, tz = int(row[14] or 0), row[17]
        keep = population >= MIN_POPULATION or feature_code == "PPLC" or cc == ALWAYS_COUNTRY
        if keep and tz:
            cities.append((geoname_id, name or ascii_name, lat, lon, cc, tz, population))

    wanted = {c[0] for c in cities} | set(country_ids)
    names = load_names(args.alt, wanted)

    for geoname_id, code in country_ids.items():
        per = names.get(geoname_id, {})
        for lang in ("ar", "fr"):
            value = pick(per.get(lang, []))
            if value:
                countries[code][lang] = value

    wikidata_ar = {}
    if args.wikidata_ar:
        for row in read_tsv(args.wikidata_ar):
            wikidata_ar[row[0]] = row[1]

    from_wikidata = 0
    places = []
    for geoname_id, en_default, lat, lon, cc, tz, population in sorted(
        cities, key=lambda c: -c[6]
    ):
        per = names.get(geoname_id, {})
        en = pick(per.get("en", [])) or en_default
        fr = pick(per.get("fr", [])) or en
        ar = pick(per.get("ar", [])) or ""
        if not ar and geoname_id in wikidata_ar:
            ar = wikidata_ar[geoname_id]
            from_wikidata += 1
        places.append(
            [int(geoname_id), en, fr, ar, round(lat, 4), round(lon, 4), cc, tz, population]
        )

    used = {p[6] for p in places}
    data = {
        "source": "GeoNames, CC BY 4.0, https://www.geonames.org"
        + ("; Arabic names also from Wikidata, CC0" if from_wikidata else ""),
        "fields": ["id", "en", "fr", "ar", "lat", "lon", "country", "tz", "population"],
        "countries": {code: v for code, v in sorted(countries.items()) if code in used},
        "places": places,
    }
    Path(args.out).write_text(
        json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8"
    )
    with_ar = sum(1 for p in places if p[3])
    print(
        f"{len(places)} places in {len(data['countries'])} countries; Arabic names for {with_ar} "
        f"({from_wikidata} from Wikidata)"
    )


if __name__ == "__main__":
    main()
