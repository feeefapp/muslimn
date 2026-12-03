#!/usr/bin/env python3
"""Fetches Arabic labels for the places in app/assets/places.json from Wikidata.

Wikidata's data is CC0 (public domain). A place is matched by its GeoNames id (property P1566), so
the only thing sent is a list of public place ids. Writes `geonameid<TAB>label` lines; the builder
(`build_places.py --wikidata-ar`) uses a label only where GeoNames has no Arabic name.

    python3 -I data/scripts/fetch_wikidata_ar.py --places app/assets/places.json \\
        --out data/raw/wikidata-ar.tsv
"""

import argparse
import json
import re
import time
import urllib.parse
import urllib.request
from pathlib import Path

ENDPOINT = "https://query.wikidata.org/sparql"
USER_AGENT = "MuslimnPlacesBuilder/0.1 (open-source offline prayer app; data build script)"
BATCH = 250
ARABIC = re.compile(r"[؀-ۿ]")


def query(ids):
    values = " ".join(f'"{i}"' for i in ids)
    sparql = (
        f"SELECT ?id ?l WHERE {{ VALUES ?id {{ {values} }} "
        f'?c wdt:P1566 ?id . ?c rdfs:label ?l FILTER(lang(?l)="ar") }}'
    )
    body = urllib.parse.urlencode({"query": sparql}).encode()
    request = urllib.request.Request(
        ENDPOINT,
        data=body,
        headers={"User-Agent": USER_AGENT, "Accept": "application/sparql-results+json"},
    )
    for attempt in range(4):
        try:
            with urllib.request.urlopen(request, timeout=90) as response:
                return json.load(response)["results"]["bindings"]
        except Exception as error:  # rate limit or a transient failure: back off and retry
            if attempt == 3:
                raise
            print(f"retrying after {error}")
            time.sleep(5 * (attempt + 1))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--places", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    ids = [str(p[0]) for p in json.loads(Path(args.places).read_text(encoding="utf-8"))["places"]]
    labels = {}
    for start in range(0, len(ids), BATCH):
        for row in query(ids[start : start + BATCH]):
            label = row["l"]["value"].strip()
            if ARABIC.search(label):
                labels.setdefault(row["id"]["value"], label)
        print(f"{min(start + BATCH, len(ids))}/{len(ids)}: {len(labels)} labels")
        time.sleep(1)

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(
        "".join(f"{i}\t{labels[i]}\n" for i in sorted(labels, key=int)), encoding="utf-8"
    )


if __name__ == "__main__":
    main()
