#!/usr/bin/env python3
"""Maps cpfair/quran-tajweed (CC BY 4.0) onto our Tanzil text.

The annotations index the Tanzil Uthmani file of April 2017; ours is v1.1 (2021). 309 ayat were
re-spelled in between (mostly the hamza of "al-akhira" and similar), which shifts offsets. Each
annotation is moved through a character alignment of the old and the new ayah, then checked
against what its rule needs to cover. Writes data/tajweed/tajweed.json:
  {"rules": [...], "ayat": {"s:a": [[rule_index, start, end], ...]}}
Offsets are Unicode code points of the ayah text, which equal UTF-16 units for Arabic.
"""
import difflib, json, sys, unicodedata
from pathlib import Path

root = Path(__file__).resolve().parents[2]
raw = root / "data/raw"
new_path = raw / "tanzil-uthmani/quran-uthmani.txt"
old_path = raw / "tajweed-cpfair/old-uthmani.txt"
ann_path = raw / "tajweed-cpfair/tajweed.hafs.uthmani-pause-sajdah.json"
out_path = root / "data/tajweed/tajweed.json"


def read(path):
    out = {}
    for line in path.read_text(encoding="utf8").splitlines():
        p = line.split("|")
        if len(p) == 3:
            out[(int(p[0]), int(p[1]))] = p[2]
    return out


def basmala_prefix(surah, ayah, text):
    """Length of the basmala Tanzil prepends to the first ayah of a surah (not 1, not 9).

    Our base pack stores the basmala once and strips it from those ayat, so marks must move.
    The basmala is the first four words; surah 95 and 97 spell it with a stray shadda, which
    does not change the word count."""
    if ayah != 1 or surah in (1, 9):
        return 0
    words = text.split(" ")
    if len(words) < 5 or not words[0].startswith("\u0628"):
        return 0
    return len(" ".join(words[:4])) + 1


def position_map(old, new):
    """For each boundary 0..len(old), the matching boundary in new."""
    m = [0] * (len(old) + 1)
    sm = difflib.SequenceMatcher(None, old, new, autojunk=False)
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == "equal":
            for k in range(i2 - i1 + 1):
                m[i1 + k] = j1 + k
        else:
            span_o, span_n = max(i2 - i1, 1), j2 - j1
            for k in range(i2 - i1 + 1):
                m[i1 + k] = j1 + round(span_n * k / span_o)
    return m


def main():
    new, old = read(new_path), read(old_path)
    ann = json.loads(ann_path.read_text(encoding="utf8"))
    rules = sorted({a["rule"] for e in ann for a in e["annotations"]})
    index = {r: i for i, r in enumerate(rules)}
    ayat, moved, dropped, total = {}, 0, 0, 0
    for e in ann:
        key = (e["surah"], e["ayah"])
        o, n = old[key], new[key]
        pm = position_map(o, n) if o != n else None
        cut = basmala_prefix(key[0], key[1], n)
        rows = []
        for a in e["annotations"]:
            total += 1
            s, t = a["start"], a["end"]
            if pm:
                s2, t2 = pm[s], pm[t]
                moved += (s2, t2) != (s, t)
                s, t = s2, t2
            s, t = max(s - cut, 0), t - cut
            if t <= s or t > len(n) - cut:
                dropped += 1
                continue
            rows.append([index[a["rule"]], s, t])
        rows.sort(key=lambda r: (r[1], r[2], r[0]))
        ayat[f"{key[0]}:{key[1]}"] = rows
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(
        json.dumps({"rules": rules, "ayat": ayat}, ensure_ascii=False, separators=(",", ":")),
        encoding="utf8",
    )
    print(f"{total} annotations, {moved} moved, {dropped} dropped -> {out_path}")


if __name__ == "__main__":
    sys.exit(main())
