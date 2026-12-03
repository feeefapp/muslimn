#!/bin/sh
# Builds the Android release: a signed APK (for GitHub) and an AAB (for Google Play).
#
#   scripts/release-android.sh <pack-dir>
#
# <pack-dir> (with editions/ beside the base pack, see scripts/editions.sh) holds the release-signed pack (base.db.zst, manifest.json, manifest.sig). The app is built to
# trust only the keys in core/muslimn-pack/release_keys.json. Signing: set MUSLIMN_ANDROID_KEYS to a
# properties file (storeFile, storePassword, keyAlias, keyPassword); the upload key is made once with
# keytool and kept outside the repository (~/.muslimn). Without it the build is debug-signed and must not
# be distributed. Output: out/release/Muslimn-<version>-android.{apk,aab}, with their lines in SHA256SUMS.txt.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
pack=$(cd "${1:?usage: scripts/release-android.sh <pack-dir>}" && pwd)
app_dir="$root/app"
. "$root/scripts/editions.sh"
out="$root/out/release"
packs="$app_dir/assets/packs"

for f in base.db.zst manifest.json manifest.sig; do
  [ -f "$pack/$f" ] || { echo "missing $pack/$f" >&2; exit 1; }
done
[ -n "${MUSLIMN_ANDROID_KEYS:-}" ] || echo "warning: MUSLIMN_ANDROID_KEYS not set, the build is debug-signed" >&2

keys=$(python3 -c "import json;print(','.join(k['public'] for k in json.load(open('$root/core/muslimn-pack/release_keys.json'))['keys']))")
version=$(sed -n 's/^version: *\([0-9.]*\)+\([0-9]*\)$/\1/p' "$app_dir/pubspec.yaml")
build=$(sed -n 's/^version: *\([0-9.]*\)+\([0-9]*\)$/\2/p' "$app_dir/pubspec.yaml")

backup=$(mktemp -d)
restore() { editions_restore; rm -f "$packs"/base.db.zst "$packs"/manifest.json "$packs"/manifest.sig; cp -p "$backup"/* "$packs"/ 2>/dev/null || true; rm -rf "$backup"; }
cp -p "$packs"/base.db.zst "$packs"/manifest.json "$packs"/manifest.sig "$backup"/ 2>/dev/null || true
trap restore EXIT
cp "$pack"/base.db.zst "$pack"/manifest.json "$pack"/manifest.sig "$packs"/
editions_swap "$pack" "$app_dir"

cd "$app_dir"
for kind in apk appbundle; do
  flutter build "$kind" --release --build-name "$version" --build-number "$build" \
    --dart-define=MUSLIMN_PACK_KEYS="$keys"
done

mkdir -p "$out"
cp build/app/outputs/flutter-apk/app-release.apk "$out/Muslimn-$version-android.apk"
cp build/app/outputs/bundle/release/app-release.aab "$out/Muslimn-$version-android.aab"
cd "$out"
sed -i.bak '/-android\./d' SHA256SUMS.txt 2>/dev/null || true
rm -f SHA256SUMS.txt.bak
shasum -a 256 "Muslimn-$version-android.apk" "Muslimn-$version-android.aab" >> SHA256SUMS.txt
echo "done: $out"
