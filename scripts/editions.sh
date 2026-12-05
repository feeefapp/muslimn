# Sourced by the release scripts: swaps the release-signed translation and tafsir packs into
# app/assets/editions for the build and puts the dev-signed ones back afterwards.
#
# <pack-dir>/editions/ holds <id>.db.zst, <id>.manifest.json and <id>.manifest.sig for every bundled
# edition (build them with `muslimn-packer build-edition` / `build-hadith --key-file ...`, one per id in the
# Makefile's EDITIONS and HADITH_BUNDLED). A release without them would ship a reader with no translation, so a missing one is an error.

EDITION_IDS="tr-fr-hamidullah tr-en-saheeh tafsir-ar-muyassar hadith-bukhari hadith-muslim hadith-abudawud hadith-tirmidhi hadith-nasai hadith-ibnmajah hadith-malik hadith-darimi adhkar mosques-dz map-dz tajweed-hafs"

editions_swap() { # <pack-dir> <app-dir>
  _src="$1/editions"; _dst="$2/assets/editions"
  for id in $EDITION_IDS; do
    for ext in db.zst manifest.json manifest.sig; do
      [ -f "$_src/$id.$ext" ] || { echo "missing $_src/$id.$ext" >&2; exit 1; }
    done
  done
  _ed_backup=$(mktemp -d)
  cp -p "$_dst"/* "$_ed_backup"/ 2>/dev/null || true
  _ed_dst="$_dst"
  cp "$_src"/* "$_dst"/
}

editions_restore() {
  [ -n "${_ed_backup:-}" ] || return 0
  rm -f "$_ed_dst"/*
  cp -p "$_ed_backup"/* "$_ed_dst"/ 2>/dev/null || true
  rm -rf "$_ed_backup"
}
