#!/usr/bin/env bash
# CI gate for design/: fails if any generated artifact is stale.
#   - icon font, codepoint map, CSS and Dart file match icons/src, icons.json and codepoints.json
#   - specimen.html matches icons and tokens
#   - icons/src matches icons/draw (only when Python deps are installed; set REQUIRE_PY=1 to insist)
set -euo pipefail
cd "$(dirname "$0")/.."

bash scripts/build-icons.sh --check
bash scripts/build-specimen.sh --check

if "${PYTHON:-python3}" -c "import pathops, fontTools" 2>/dev/null; then
  bash scripts/outline-icons.sh --check
elif [ "${REQUIRE_PY:-0}" = "1" ]; then
  echo "check: python deps missing (pip install -r design/requirements.txt)" >&2
  exit 1
else
  echo "check: skipped outline check (fonttools / skia-pathops not installed)"
fi
