#!/usr/bin/env bash
# Outline stroke-drawn custom icons (icons/draw) into filled glyph sources (icons/src).
#   scripts/outline-icons.sh [name ...]   outline everything, or only the named icons
#   scripts/outline-icons.sh --check      verify icons/src still matches icons/draw
# Needs Python 3.10+ with fonttools and skia-pathops: pip install -r requirements.txt
set -euo pipefail
cd "$(dirname "$0")/.."
exec "${PYTHON:-python3}" -I scripts/outline_icons.py "$@"
