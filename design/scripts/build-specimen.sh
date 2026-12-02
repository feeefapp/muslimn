#!/usr/bin/env bash
# Regenerate the icon grid and the tokens blob inside specimen.html (needs only Node >= 22).
#   scripts/build-specimen.sh            rewrite
#   scripts/build-specimen.sh --check    fail if stale
set -euo pipefail
cd "$(dirname "$0")/.."
exec node scripts/build-specimen.mjs "$@"
