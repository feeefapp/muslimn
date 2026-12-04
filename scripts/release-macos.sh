#!/bin/sh
# Builds the macOS release: a universal (arm64 + x86_64) app that trusts the project's release keys,
# bundles a release-signed base pack, is signed with a Developer ID, and ships as a DMG and a zip.
#
#   scripts/release-macos.sh <pack-dir>
#
# <pack-dir> (with editions/ beside the base pack, see scripts/editions.sh) holds base.db.zst, manifest.json and manifest.sig, signed with a release key (never
# `--dev-key`: the release app refuses those). See docs/releasing.md. Output goes to out/release/.
#
# Environment:
#   MUSLIMN_SIGN_IDENTITY   codesign identity (default: the first "Developer ID Application" in the keychain;
#                        "-" signs ad hoc, which macOS refuses to open once downloaded: for checking builds)
#   MUSLIMN_NOTARY_PROFILE  a `xcrun notarytool store-credentials` profile; when set the DMG is notarized
#                        and stapled, otherwise it is signed only (Gatekeeper asks on first open)
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
pack=$(cd "${1:?usage: scripts/release-macos.sh <pack-dir>}" && pwd)
app_dir="$root/app"
. "$root/scripts/editions.sh"
out="$root/out/release"
packs="$app_dir/assets/packs"

for f in base.db.zst manifest.json manifest.sig; do
  [ -f "$pack/$f" ] || { echo "missing $pack/$f" >&2; exit 1; }
done

keys=$(python3 -c "import json;print(','.join(k['public'] for k in json.load(open('$root/core/muslimn-pack/release_keys.json'))['keys']))")
version=$(sed -n 's/^version: *\([0-9.]*\)+\([0-9]*\)$/\1/p' "$app_dir/pubspec.yaml")
build=$(sed -n 's/^version: *\([0-9.]*\)+\([0-9]*\)$/\2/p' "$app_dir/pubspec.yaml")
identity=${MUSLIMN_SIGN_IDENTITY:-$(security find-identity -v -p codesigning | sed -n 's/.*"\(Developer ID Application[^"]*\)".*/\1/p' | head -1)}
[ -n "$identity" ] || { echo "no Developer ID Application identity; set MUSLIMN_SIGN_IDENTITY" >&2; exit 1; }
echo "version $version ($build), signing as: $identity"
if [ "$identity" = "-" ]; then
  sign_flags="--timestamp=none"
else
  sign_flags="--options runtime --timestamp"
fi

# The dev-signed pack that local runs bundle is put back afterwards.
backup=$(mktemp -d)
restore() { editions_restore; rm -f "$packs"/base.db.zst "$packs"/manifest.json "$packs"/manifest.sig; cp -p "$backup"/* "$packs"/ 2>/dev/null || true; rm -rf "$backup"; }
cp -p "$packs"/base.db.zst "$packs"/manifest.json "$packs"/manifest.sig "$backup"/ 2>/dev/null || true
trap restore EXIT
cp "$pack"/base.db.zst "$pack"/manifest.json "$pack"/manifest.sig "$packs"/
editions_swap "$pack" "$app_dir"

cd "$app_dir"
flutter build macos --release --build-name "$version" --build-number "$build" \
  --dart-define=MUSLIMN_PACK_KEYS="$keys"

built="$app_dir/build/macos/Build/Products/Release/Muslimn.app"
rm -rf "$out" && mkdir -p "$out/stage"
app="$out/stage/Muslimn.app"
ditto "$built" "$app"

# Sign inside out: every nested library and framework first, then the app with the sandbox
# entitlements and the hardened runtime.
find "$app/Contents/Frameworks" -maxdepth 1 \( -name '*.framework' -o -name '*.dylib' \) | while read -r item; do
  # shellcheck disable=SC2086
  codesign --force $sign_flags --sign "$identity" "$item"
done
# shellcheck disable=SC2086
codesign --force $sign_flags \
  --entitlements "$app_dir/macos/Runner/Release.entitlements" --sign "$identity" "$app"
codesign --verify --deep --strict --verbose=2 "$app"

name="Muslimn-$version-macos"
# The styled DMG (background, window size, icon positions) comes from installer/macos; dmgbuild writes the
# Finder layout directly, so no Finder session is needed. Installed on first use into a throwaway venv.
dmgvenv="${TMPDIR:-/tmp}/muslimn-dmgbuild"
[ -x "$dmgvenv/bin/dmgbuild" ] || { python3 -m venv "$dmgvenv" && "$dmgvenv/bin/pip" install -q dmgbuild; }
"$dmgvenv/bin/dmgbuild" -s "$root/installer/macos/dmg_settings.py" -D app_path="$app" -D assets="$root/installer/macos" "Muslimn" "$out/$name.dmg"
# shellcheck disable=SC2086
codesign --force $sign_flags --sign "$identity" "$out/$name.dmg"

if [ -n "${MUSLIMN_NOTARY_PROFILE:-}" ]; then
  xcrun notarytool submit "$out/$name.dmg" --keychain-profile "$MUSLIMN_NOTARY_PROFILE" --wait
  xcrun stapler staple "$out/$name.dmg"
else
  echo "not notarized (set MUSLIMN_NOTARY_PROFILE to notarize)"
fi

rm -f "$out/stage/Applications"
ditto -c -k --keepParent "$app" "$out/$name.zip"
rm -rf "$out/stage"
cp "$pack"/base.db.zst "$pack"/manifest.json "$pack"/manifest.sig "$out"/
(cd "$out" && shasum -a 256 "$name.dmg" "$name.zip" base.db.zst manifest.json manifest.sig > SHA256SUMS.txt)
ls -la "$out"
