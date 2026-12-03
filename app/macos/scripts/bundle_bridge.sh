#!/bin/sh
# Xcode build phase: builds libmuslimn_bridge (the Rust core) and places it, signed, in the app's
# Contents/Frameworks, where `FfiEngine` looks first. The sandboxed app cannot load a library from
# anywhere else.
#
# Debug builds trust the public development key (`dev-key`), so they accept the dev-signed pack
# that `make app-pack` bundles. Release builds never do: they verify against the release key only.
set -eu

PATH="$HOME/.cargo/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
root="$SRCROOT/../.."
dest="$BUILT_PRODUCTS_DIR/$FRAMEWORKS_FOLDER_PATH"
mkdir -p "$dest"

if [ "$CONFIGURATION" = "Release" ]; then
  triples=""
  for arch in ${ARCHS:-$(uname -m)}; do
    case "$arch" in
      arm64) triples="$triples aarch64-apple-darwin" ;;
      x86_64) triples="$triples x86_64-apple-darwin" ;;
    esac
  done
  libs=""
  for triple in $triples; do
    cargo build --manifest-path "$root/Cargo.toml" -p muslimn-bridge --release --locked --target "$triple"
    libs="$libs $root/target/$triple/release/libmuslimn_bridge.dylib"
  done
  # shellcheck disable=SC2086
  lipo -create $libs -output "$dest/libmuslimn_bridge.dylib"
else
  cargo build --manifest-path "$root/Cargo.toml" -p muslimn-bridge --features dev-key --locked
  cp "$root/target/debug/libmuslimn_bridge.dylib" "$dest/libmuslimn_bridge.dylib"
fi

codesign --force --sign "${EXPANDED_CODE_SIGN_IDENTITY:--}" --timestamp=none "$dest/libmuslimn_bridge.dylib"
