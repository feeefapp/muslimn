#!/usr/bin/env python3
"""Copy the Phosphor thin glyphs listed in icons/icons.json into icons/src.

    import_phosphor.py <phosphor-core-checkout>

The checkout is the unpacked github.com/phosphor-icons/core release named in
icons.json ("upstream.phosphor.version", release tag vX.Y.Z). Files are copied byte for byte from
``assets/thin/<name>-thin.svg``, so every imported glyph is exactly what Phosphor
ships. The upstream LICENSE must equal icons/LICENSE-phosphor, otherwise the
script stops: re-read the new license before importing.

stdlib only; the checkout is treated as data and nothing in it is executed.
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ICONS = ROOT / "icons"


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    upstream = Path(sys.argv[1])
    meta = json.loads((ICONS / "icons.json").read_text(encoding="utf-8"))
    version = json.loads((upstream / "package.json").read_text(encoding="utf-8")).get("version")
    pin = meta["upstream"]["phosphor"]
    expected = pin["version"]
    # the v2.0.8 release tag still carries "version": "2.0.7" in its package.json
    if version != pin["packageJsonVersion"]:
        print(f"checkout package.json says {version}, icons.json pins release {expected} ({pin['packageJsonVersion']})", file=sys.stderr)
        return 1
    if (upstream / "LICENSE").read_text(encoding="utf-8") != (ICONS / "LICENSE-phosphor").read_text(encoding="utf-8"):
        print("upstream LICENSE differs from icons/LICENSE-phosphor: read it, update the copy, then retry", file=sys.stderr)
        return 1
    (ICONS / "src").mkdir(parents=True, exist_ok=True)
    count = 0
    for name, entry in meta["icons"].items():
        if entry["source"] != "phosphor":
            continue
        asset = upstream / "assets" / "thin" / f"{entry['phosphor']}-thin.svg"
        if not asset.is_file():
            print(f"{name}: {asset.name} not found upstream", file=sys.stderr)
            return 1
        shutil.copyfile(asset, ICONS / "src" / f"{name}.svg")
        count += 1
    print(f"imported {count} Phosphor thin glyphs ({expected})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
