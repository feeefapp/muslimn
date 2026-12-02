#!/usr/bin/env bash
# Rebuild fonts/dist (Amiri Quran + Deen Sans subsets) from the pinned upstream releases.
#   scripts/build-fonts.sh                     download both archives, verify sha256, build
#   scripts/build-fonts.sh --archive ID=PATH   reuse a local archive (still sha256 checked); ids: amiri-quran, ibm-plex-sans-arabic
# Needs Python 3.10+ with fonttools and brotli: pip install -r requirements.txt
set -euo pipefail
cd "$(dirname "$0")/.."
exec "${PYTHON:-python3}" -I scripts/build_fonts.py "$@"
