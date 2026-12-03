#!/usr/bin/env bash
# Build the Muslimn icon font and its Dart/CSS/JSON companions.
#   scripts/build-icons.sh            rebuild icons/dist (and append new names to icons/codepoints.json)
#   scripts/build-icons.sh --check    fail if dist or codepoints.json is out of date (use in CI)
# Needs Node >= 22 and pnpm; installs the pinned toolchain on first run.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ ! -d node_modules/fantasticon ]; then
  pnpm install --frozen-lockfile
fi

exec node scripts/build-icons.mjs "$@"
