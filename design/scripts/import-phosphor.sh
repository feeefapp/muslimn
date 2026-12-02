#!/usr/bin/env bash
# Copy the Phosphor thin glyphs named in icons/icons.json into icons/src, byte for byte.
#   scripts/import-phosphor.sh <unpacked phosphor-icons/core release, see icons.json for the version>
# Needs only Python 3.10+ (standard library). Stops if the upstream LICENSE changed.
set -euo pipefail
cd "$(dirname "$0")/.."
exec "${PYTHON:-python3}" -I scripts/import_phosphor.py "$@"
