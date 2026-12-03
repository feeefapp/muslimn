#!/bin/sh
# Pod script phase: builds libmuslimn_bridge.a with cargo for the SDK Xcode is building.
#
# Debug builds trust the public development key (`dev-key`) so they accept the dev-signed pack that
# `make app-pack` bundles. Release and Profile builds never do: they verify against the release key.
set -eu

PATH="$HOME/.cargo/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
root="$PODS_TARGET_SRCROOT/../../.."
out="$PODS_TARGET_SRCROOT/build/$CONFIGURATION-$PLATFORM_NAME"
mkdir -p "$out"

# Xcode's compiler environment points at the iOS SDK; cargo must see its own host toolchain for
# build scripts, and the cc crate picks the SDK from the target.
unset SDKROOT LIBRARY_PATH CPATH CC CXX LD
export IPHONEOS_DEPLOYMENT_TARGET="${IPHONEOS_DEPLOYMENT_TARGET:-15.0}"

libs=""
for arch in ${ARCHS:-arm64}; do
  case "$PLATFORM_NAME:$arch" in
    iphoneos:arm64) triple=aarch64-apple-ios ;;
    iphonesimulator:arm64) triple=aarch64-apple-ios-sim ;;
    iphonesimulator:x86_64) triple=x86_64-apple-ios ;;
    *) echo "error: no Rust target for $PLATFORM_NAME $arch" >&2; exit 1 ;;
  esac
  if [ "$CONFIGURATION" = "Debug" ]; then
    cargo build --manifest-path "$root/Cargo.toml" -p muslimn-bridge --features dev-key --locked --target "$triple"
    libs="$libs $root/target/$triple/debug/libmuslimn_bridge.a"
  else
    cargo build --manifest-path "$root/Cargo.toml" -p muslimn-bridge --release --locked --target "$triple"
    libs="$libs $root/target/$triple/release/libmuslimn_bridge.a"
  fi
done

# shellcheck disable=SC2086
lipo -create $libs -output "$out/libmuslimn_bridge.a"
