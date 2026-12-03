#!/usr/bin/env python3
"""Build Muslimn's two font families from their upstream releases.

    build_fonts.py                              download the pinned archives and build fonts/dist
    build_fonts.py --archive ID=PATH ...        use archives you already have (still sha256 checked)

Families
    Amiri Quran    Quran text. Every glyph and every layout feature kept (tajweed marks, small
                   alef, dagger alef, waqf signs, ayah-end enclosing digits); only hinting and
                   unused tables are dropped. OFL 1.1, no Reserved Font Name, so the name stays.
    Deen Sans      UI face: IBM Plex Sans Arabic ExtraLight 200, Light 300, Medium 500, subset to
                   Arabic + Latin-1 + digits + punctuation. The upstream Reserved Font Name is
                   "Plex", so the subset is renamed (OFL 1.1 section 3) and carries the upstream
                   copyright and license.

Everything downloaded is data: archives are hashed before use, only the members named in
fonts/sources.json are read (by exact name), and the subsetter runs on files in a fresh
temporary directory. Needs fonttools and brotli (pip install -r requirements.txt).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import Glyph

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "fonts"
DIST = FONTS / "dist"
SOURCES = json.loads((FONTS / "sources.json").read_text(encoding="utf-8"))["fonts"]

# Layout features kept for the UI face: joining forms, ligatures (lam-alef), kerning, mark positioning.
UI_FEATURES = "ccmp,locl,calt,liga,rlig,init,medi,fina,isol,rtlm,kern,mark,mkmk,curs"
# Name records worth keeping: copyright, family/style, unique id, full, version, postscript,
# trademark, manufacturer, designer, description, URLs, license, typographic family/style.
KEEP_NAME_IDS = "0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,16,17"

UI_FAMILY = "Deen Sans"
UI_WEIGHTS = {  # upstream member -> (style name, weight class)
    "ibm-plex-sans-arabic/fonts/complete/ttf/IBMPlexSansArabic-ExtraLight.ttf": ("ExtraLight", 200),
    "ibm-plex-sans-arabic/fonts/complete/ttf/IBMPlexSansArabic-Light.ttf": ("Light", 300),
    "ibm-plex-sans-arabic/fonts/complete/ttf/IBMPlexSansArabic-Medium.ttf": ("Medium", 500),
}
# French typography wants a narrow no-break space (before ; : ! ? and inside guillemets) and a thin space.
# The upstream face has neither, so add empty glyphs of the right width instead of falling back.
EXTRA_SPACES = [(0x202F, "uni202F", 200), (0x2009, "uni2009", 200)]


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def load_archive(font_id: str, spec: dict, local: dict[str, Path]) -> zipfile.ZipFile:
    if font_id in local:
        data = local[font_id].read_bytes()
        origin = str(local[font_id])
    else:
        req = urllib.request.Request(spec["url"], headers={"User-Agent": "muslimn-build-fonts"})
        with urllib.request.urlopen(req, timeout=120) as response:  # noqa: S310 (pinned https URL)
            data = response.read()
        origin = spec["url"]
    if sha256(data) != spec["archiveSha256"]:
        raise SystemExit(f"{font_id}: sha256 of {origin} is {sha256(data)}, pinned {spec['archiveSha256']}")
    print(f"{font_id}: archive ok ({len(data)} bytes) from {origin}")
    tmp = tempfile.SpooledTemporaryFile(max_size=64 * 1024 * 1024)
    tmp.write(data)
    return zipfile.ZipFile(tmp)


def read_member(font_id: str, archive: zipfile.ZipFile, member: str, expected: str) -> bytes:
    data = archive.read(member)  # exact member name, never a path derived from the archive listing
    if sha256(data) != expected:
        raise SystemExit(f"{font_id}: {member} sha256 {sha256(data)}, pinned {expected}")
    return data


def run_subset(src: Path, out: Path, unicodes: list[str], features: str) -> None:
    cmd = [
        sys.executable, "-I", "-m", "fontTools.subset", str(src), f"--output-file={out}",
        *unicodes, f"--layout-features={features}", f"--name-IDs={KEEP_NAME_IDS}",
        "--no-hinting", "--drop-tables+=meta,DSIG", "--notdef-outline", "--name-languages=*",
    ]
    subprocess.run(cmd, check=True, cwd=ROOT)


def rename_ui(font: TTFont, style: str, weight: int, upstream_version: str) -> None:
    ps = f"{UI_FAMILY.replace(' ', '')}-{style}"
    full = f"{UI_FAMILY} {style}"
    name = font["name"]
    texts = {
        1: full,
        2: "Regular",
        3: f"{upstream_version};MUSLIMN;{ps}",
        4: full,
        5: f"Version {upstream_version}; subset",
        6: ps,
        10: "Muslimn UI face: an Arabic and Latin subset of an SIL OFL 1.1 typeface, renamed as the license requires. See OFL.txt.",
        16: UI_FAMILY,
        17: style,
    }
    for name_id, text in texts.items():
        name.removeNames(nameID=name_id)
        name.setName(text, name_id, 3, 1, 0x409)
        name.setName(text, name_id, 1, 0, 0)
    assert font["OS/2"].usWeightClass == weight, (style, font["OS/2"].usWeightClass)


def add_spaces(font: TTFont) -> None:
    order = font.getGlyphOrder()
    cmap_tables = [t for t in font["cmap"].tables if t.isUnicode()]
    for codepoint, glyph_name, advance in EXTRA_SPACES:
        if any(codepoint in t.cmap for t in cmap_tables):
            continue
        order.append(glyph_name)
        glyph = Glyph()
        glyph.numberOfContours = 0
        font["glyf"].glyphs[glyph_name] = glyph
        font["hmtx"].metrics[glyph_name] = (advance, 0)
        for table in cmap_tables:
            table.cmap[codepoint] = glyph_name
    font.setGlyphOrder(order)
    font["glyf"].glyphOrder = order


def save(font: TTFont, stem: str) -> tuple[int, int]:
    DIST.mkdir(parents=True, exist_ok=True)
    font.flavor = None
    font.save(DIST / f"{stem}.ttf")
    woff = TTFont(DIST / f"{stem}.ttf", recalcTimestamp=False)
    woff.flavor = "woff2"
    woff.save(DIST / f"{stem}.woff2")
    return (DIST / f"{stem}.ttf").stat().st_size, (DIST / f"{stem}.woff2").stat().st_size


def build(font_id: str, local: dict[str, Path]) -> list[tuple[str, int, int]]:
    spec = SOURCES[font_id]
    archive = load_archive(font_id, spec, local)
    out_dir = FONTS / ("amiri-quran" if font_id == "amiri-quran" else "deen-sans")
    license_bytes = read_member(font_id, archive, spec["licenseMember"], spec["licenseSha256"])
    license_file = out_dir / "OFL.txt"
    if license_file.exists() and license_file.read_bytes() != license_bytes:
        raise SystemExit(f"{license_file} differs from upstream license: review it before updating")
    out_dir.mkdir(parents=True, exist_ok=True)
    license_file.write_bytes(license_bytes)

    rows = []
    with tempfile.TemporaryDirectory(prefix=f"muslimn-font-{font_id}-") as tmp_name:
        tmp = Path(tmp_name)
        for member, digest in spec["members"].items():
            src = tmp / Path(member).name
            src.write_bytes(read_member(font_id, archive, member, digest))
            subset_path = tmp / f"subset-{src.name}"
            if font_id == "amiri-quran":
                run_subset(src, subset_path, ["--unicodes=*"], "*")
                font = TTFont(subset_path, recalcTimestamp=False)
                stem = "AmiriQuran-Regular"
            else:
                style, weight = UI_WEIGHTS[member]
                run_subset(src, subset_path, [f"--unicodes-file={FONTS / 'subsets' / 'deen-sans.unicodes.txt'}"], UI_FEATURES)
                font = TTFont(subset_path, recalcTimestamp=False)
                rename_ui(font, style, weight, "1.005")
                add_spaces(font)
                stem = f"{UI_FAMILY.replace(' ', '')}-{style}"
            ttf_size, woff2_size = save(font, stem)
            rows.append((stem, ttf_size, woff2_size))
    return rows


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--archive", action="append", default=[], metavar="ID=PATH", help="use a local archive for a font id")
    args = ap.parse_args()
    local = {}
    for item in args.archive:
        font_id, _, path = item.partition("=")
        if font_id not in SOURCES or not path:
            raise SystemExit(f"--archive expects one of {sorted(SOURCES)} as ID=PATH, got {item!r}")
        local[font_id] = Path(path)

    rows = []
    for font_id in SOURCES:
        rows += build(font_id, local)
    print(f"\n{'file':28s} {'ttf':>9s} {'woff2':>9s}")
    for stem, ttf, woff2 in rows:
        print(f"{stem:28s} {ttf:9d} {woff2:9d}")
    print(f"{'total':28s} {sum(r[1] for r in rows):9d} {sum(r[2] for r in rows):9d}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
