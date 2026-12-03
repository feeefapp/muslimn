#!/usr/bin/env python3
"""Prints completion per workstream and overall from docs/plan.md checkboxes."""
import re
from pathlib import Path

text = (Path(__file__).resolve().parent.parent / "docs/plan.md").read_text()
total = done = 0
for block in re.split(r"(?m)^## ", text)[1:]:
    title, *lines = block.splitlines()
    items = [l for l in lines if re.match(r"- \[[ x]\] ", l)]
    if not items:
        continue
    d = sum(1 for l in items if l.startswith("- [x]"))
    total += len(items); done += d
    print(f"{title:<42} {d:>2}/{len(items):<2} {100 * d // len(items):>3}%")
print(f"{'OVERALL':<42} {done:>2}/{total:<2} {100 * done // total:>3}%")
