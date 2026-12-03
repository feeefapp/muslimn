#!/usr/bin/env python3
"""Turn stroke-drawn custom icons into filled glyph outlines.

Custom Muslimn icons are *drawn* with strokes in ``icons/draw/<name>.svg`` using the
exact Phosphor "thin" recipe (256 grid, 8 unit round stroke). An icon font needs
filled shapes, so this script strokes every shape with Skia (skia-pathops), unions
the result and writes ``icons/src/<name>.svg`` in the same shape Phosphor ships
for its filled assets (one ``<path>``, ``fill="currentColor"``).

The stroke rule is enforced here: any stroke that is not 8 units wide with round
caps and joins is rejected, so custom icons cannot drift from the Phosphor weight.

Usage:
    outline_icons.py [name ...]       write icons/src for the given drawings (default: all)
    outline_icons.py --check          verify icons/src still matches icons/draw (area and
                                      bounds within tolerance; float noise across platforms
                                      makes a byte comparison unreliable)

Needs: fonttools, skia-pathops (see design/requirements.txt).
"""
from __future__ import annotations

import argparse
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

import pathops
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.svgLib.path import parse_path
from fontTools.svgLib.path.shapes import PathBuilder

ROOT = Path(__file__).resolve().parent.parent
DRAW = ROOT / "icons" / "draw"
SRC = ROOT / "icons" / "src"

SVG_NS = "{http://www.w3.org/2000/svg}"
GRID = 256
STROKE = 8  # Phosphor thin
SHAPES = {"path", "circle", "ellipse", "rect", "line", "polyline", "polygon"}
INHERITED = ("fill", "stroke", "stroke-width", "stroke-linecap", "stroke-linejoin")
CONIC_TOLERANCE = 0.1  # grid units; 0.1 of 256 is about 0.01px at 24px
AREA_TOLERANCE = 0.005  # relative, for --check


def fmt(v: float) -> str:
    s = f"{v:.2f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def local(tag: str) -> str:
    return tag.removeprefix(SVG_NS)


def shape_to_path(el: ET.Element) -> pathops.Path:
    tag = local(el.tag)
    el.tag = tag  # PathBuilder matches on bare tag names
    builder = PathBuilder()
    builder.add_path_from_element(el)
    path = pathops.Path()
    pen = path.getPen()
    for d in builder.paths:
        parse_path(d, pen)
    return path


def collect(root: ET.Element, inherited: dict[str, str], out: list[tuple[ET.Element, dict[str, str]]]) -> None:
    for el in root:
        tag = local(el.tag)
        style = dict(inherited)
        for key in INHERITED:
            if key in el.attrib:
                style[key] = el.attrib[key]
        if "transform" in el.attrib:
            raise SystemExit("transform is not supported: bake it into the coordinates")
        if tag == "g":
            collect(el, style, out)
        elif tag in SHAPES:
            out.append((el, style))
        elif tag in ("title", "desc", "defs"):
            continue
        else:
            raise SystemExit(f"unsupported element <{tag}>")


def outline_drawing(svg_path: Path) -> pathops.Path:
    tree = ET.parse(svg_path)
    root = tree.getroot()
    if root.attrib.get("viewBox") != f"0 0 {GRID} {GRID}":
        raise SystemExit(f"{svg_path.name}: viewBox must be '0 0 {GRID} {GRID}'")
    shapes: list[tuple[ET.Element, dict[str, str]]] = []
    collect(root, {k: root.attrib[k] for k in INHERITED if k in root.attrib}, shapes)

    result = pathops.Path()
    for el, style in shapes:
        fill = style.get("fill", "currentColor")
        stroke = style.get("stroke", "none")
        if fill == "none" and stroke == "none":
            continue  # the Phosphor bounding <rect fill="none"/>
        base = shape_to_path(el)
        parts = []
        if stroke != "none":
            width = float(style.get("stroke-width", "1"))
            if width != STROKE:
                raise SystemExit(f"{svg_path.name}: stroke-width must be {STROKE}, got {width}")
            if style.get("stroke-linecap") != "round" or style.get("stroke-linejoin") != "round":
                raise SystemExit(f"{svg_path.name}: strokes must use round caps and round joins")
            stroked = pathops.Path(base)
            stroked.stroke(STROKE, pathops.LineCap.ROUND_CAP, pathops.LineJoin.ROUND_JOIN, 4)
            stroked.convertConicsToQuads(CONIC_TOLERANCE)  # round caps and joins come out as conics
            parts.append(stroked)
        if fill != "none":
            parts.append(base)
        for part in parts:
            result = pathops.op(result, part, pathops.PathOp.UNION, fix_winding=True)
    return result


def to_svg_d(path: pathops.Path) -> str:
    pen = SVGPathPen(None, ntos=fmt)
    path.draw(pen)
    return pen.getCommands()


def write_src(name: str) -> None:
    path = outline_drawing(DRAW / f"{name}.svg")
    d = to_svg_d(path)
    svg = (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" fill="currentColor">'
        f'<path d="{d}"/></svg>\n'
    )
    SRC.mkdir(parents=True, exist_ok=True)
    (SRC / f"{name}.svg").write_text(svg, encoding="utf-8")
    x0, y0, x1, y1 = path.bounds
    print(f"{name}: {len(d)} bytes of path data, bounds {x0:.0f},{y0:.0f} to {x1:.0f},{y1:.0f}")


def read_src_path(svg_path: Path) -> pathops.Path:
    root = ET.parse(svg_path).getroot()
    path = pathops.Path()
    pen = path.getPen()
    for el in root.iter(f"{SVG_NS}path"):
        parse_path(el.attrib["d"], pen)
    return path


def check(names: list[str]) -> int:
    bad = 0
    for name in names:
        src_file = SRC / f"{name}.svg"
        if not src_file.exists():
            print(f"MISSING icons/src/{name}.svg (run outline-icons.sh)")
            bad += 1
            continue
        fresh = outline_drawing(DRAW / f"{name}.svg")
        stored = read_src_path(src_file)
        a1, a2 = abs(fresh.area), abs(stored.area)
        b1, b2 = fresh.bounds, stored.bounds
        drift = max(abs(a1 - a2) / max(a1, 1), max(abs(x - y) for x, y in zip(b1, b2)) / GRID)
        if drift > AREA_TOLERANCE:
            print(f"STALE icons/src/{name}.svg differs from icons/draw/{name}.svg (drift {drift:.3%})")
            bad += 1
    if bad:
        print(f"{bad} icon(s) out of date: run scripts/outline-icons.sh and commit icons/src")
    else:
        print(f"outline check ok ({len(names)} drawings)")
    return 1 if bad else 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("names", nargs="*", help="icon names (default: every file in icons/draw)")
    ap.add_argument("--check", action="store_true", help="verify icons/src is current")
    args = ap.parse_args()
    names = args.names or sorted(p.stem for p in DRAW.glob("*.svg"))
    if args.check:
        return check(names)
    for name in names:
        write_src(name)
    return 0


if __name__ == "__main__":
    sys.exit(main())
