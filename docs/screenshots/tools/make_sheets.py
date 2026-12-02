#!/usr/bin/env python3
"""Builds the contact sheets in sheets/ from the numbered screenshots.

    python3 docs/screenshots/tools/make_sheets.py level4 level7

With no argument it builds every sheet. A sheet is the screenshots whose number prefix is in its
group, scaled to one height and wrapped into rows on the light ground the earlier sheets use.
"""
import glob
import os
import sys

from PIL import Image

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
GROUPS = {
    "level1": range(1, 5),
    "level2": range(5, 8),
    "level3": range(8, 9),
    "level4": range(9, 12),
    "level5": range(12, 16),
    "level7": range(17, 18),
    "level8": range(18, 19),
    "level9": range(19, 20),
    "level10": range(20, 21),
    "level11": range(21, 22),
    "level12": range(22, 23),
}
GROUND = (236, 238, 232)
TILE_H = 900
GAP = 24
MAX_W = 2658


def build(name):
    numbers = GROUPS[name]
    files = sorted(
        f
        for f in glob.glob(os.path.join(HERE, "[0-9][0-9]-*.png"))
        if int(os.path.basename(f)[:2]) in numbers
    )
    if not files:
        print(f"{name}: no screenshots")
        return
    tiles = []
    for f in files:
        im = Image.open(f).convert("RGB")
        w = int(im.width * TILE_H / im.height)
        tiles.append(im.resize((w, TILE_H), Image.LANCZOS))

    rows, row, width = [], [], GAP
    for t in tiles:
        if row and width + t.width + GAP > MAX_W:
            rows.append(row)
            row, width = [], GAP
        row.append(t)
        width += t.width + GAP
    rows.append(row)

    sheet_w = max(GAP + sum(t.width + GAP for t in r) for r in rows)
    sheet_h = GAP + len(rows) * (TILE_H + GAP)
    sheet = Image.new("RGB", (sheet_w, sheet_h), GROUND)
    for i, r in enumerate(rows):
        x = GAP
        for t in r:
            sheet.paste(t, (x, GAP + i * (TILE_H + GAP)))
            x += t.width + GAP
    out = os.path.join(HERE, "sheets", f"{name}.png")
    sheet.save(out, optimize=True)
    print(f"{name}: {len(files)} screenshots -> {sheet.size[0]}x{sheet.size[1]}")


for n in sys.argv[1:] or GROUPS:
    build(n)
