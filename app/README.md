# مسلمٌ app (Muslimn)

The Flutter shell: Quran reader, search, prayer times, qibla, settings, ar/fr/en, light and dark, all offline.
The logic lives in Rust (`../core`); the app reaches it through the JSON bridge ([docs/bridge.md](../docs/bridge.md)).
The UI is the Feeef UI kit (`feeef_ui`) on `WidgetsApp`, no Material: [ADR 0007](../docs/adr/0007-feeef-ui-kit.md).

## Run it

`feeef_ui` is a private git dependency (pinned in `pubspec.yaml`, see ADR 0007). With the Feeef monorepo checked
out next to this one, work against the local copy by creating the git-ignored `pubspec_overrides.yaml`:

```yaml
dependency_overrides:
  feeef_ui:
    path: ../../ui/flutter
```

```bash
make -C .. app-pack          # builds the dev-signed Quran pack and copies it to assets/packs/ (needs data/raw)
cd .. && cargo build -p muslimn-bridge --features dev-key && cd app
flutter run -d macos         # the Xcode phase "Bundle Muslimn bridge" builds and embeds the Rust library
```

On Android and iOS the runner builds the Rust bridge itself, so there is no manual step (Rust toolchain with
the mobile targets, and on Android an NDK, are required):

```bash
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android   # Android
rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios             # iOS
flutter run -d <android-device>   # Gradle task BuildMuslimnBridge -> jniLibs/<abi>/libmuslimn_bridge.so
flutter run -d <ios-device>       # CocoaPod MuslimnBridge (ios/muslimn_bridge) -> MuslimnBridge.framework
```

Android needs JDK 17 or newer (Flutter finds Android Studio's). The CocoaPods step needs
`LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8` in the environment. The iOS integration is written but has not been built
on this machine yet (no iOS platform installed).

Debug builds trust the public development key, so they accept the dev-signed pack. Release builds do not:
they need `--dart-define=MUSLIMN_PACK_KEYS=<release public key>` and a pack signed with the matching key
([releasing.md](../docs/releasing.md)).

## Test

```bash
make -C .. app-test          # analyze + the whole suite
cd .. && cargo build -p muslimn-bridge --features dev-key && cd app && flutter test test/data_test.dart   # one file
```

The suite uses the real bridge, the real pack and the real city list. Only the clock and the Feeef account are
faked. `test/screenshots/` renders every screen to `../docs/screenshots` (set `MUSLIMN_SHOT_DIR` to write
elsewhere), so the pictures in the docs always come from the code. They are rendered by the test harness,
not captured from a device.

## Layout

```
lib/main.dart            start: show the splash (MuslimnBoot), open the support directory, bootstrap, run the app
lib/src/app/             Bootstrap (trust keys, pack install, settings), Services, MuslimnApp
lib/src/engine/          the FFI call; the only place that imports dart:ffi
lib/src/data/            repositories over the bridge, places, settings, models
lib/src/menubar/         macOS menu bar: title, host (second engine), panel, sync
lib/src/ui/              MuslimnKit (kit theme, blue primary + Muslimn type), MuslimnStack navigation, MuslimnPage/MuslimnGlow backdrop, the مٌ emblem, formatting, drawings
lib/src/features/        onboarding, quran, search, prayer, qibla, settings, places
lib/l10n/                ar, fr, en strings (gen-l10n)
assets/places.json       GeoNames-derived city list (CC BY 4.0; credited in About)
assets/backgrounds/      five bundled Today photos (dawn, day, golden, dusk, night), credited in About
assets/packs/            the base pack the app installs on first launch (not committed)
test/                    unit and widget tests, plus test/screenshots
```

## Rules for changes

- Every user-visible string goes in all three `.arb` files. Never type Quran or hadith text in code or tests:
  it comes from the pack.
- Numbers, dates, angles and times go through `MuslimnFormat` (`context.degrees`, `context.clock`, `muslimn.digits`)
  so numerals and bidi stay correct.
- Look at the screenshot before you open a pull request: light and dark, Arabic and Latin.

## App icon

`../design/app-icon/make_app_icon.py` draws the مٌ mark (meem with tanwin damma, set in Deen Sans) on the blue
gradient and writes the Android notification glyph; `dart run flutter_launcher_icons` turns the layers into every Android, iOS and macOS size
(the config is at the end of `pubspec.yaml`). Edit the script, not the generated PNGs.

## Look

The name is **مسلمٌ**; its mark is the letter **مٌ**, used for the app icon, the welcome emblem and the splash.
Blue is the primary colour (`MuslimnKit.config`, `0xFF2F6BEA`): the kit tints every neutral toward it, in light and dark.
Every page is a `MuslimnPage` (a kit `NavigationPage` with a soft blue wash behind the content, from `MuslimnGlow`).
Today starts with a bundled photograph that follows the prayer phase (`SkyBackdrop`, `SkyPhase.at`) and fades into
the page from top to bottom; the date and place sit on it in white. The photos are credited in About and in
[../docs/data-licenses.md](../docs/data-licenses.md).

## macOS menu bar

On macOS the app also shows the next prayer in the menu bar, with a panel of the day's times (and an "Open at
login" switch in Settings), from a second Flutter engine in the same process: [../docs/menu-bar.md](../docs/menu-bar.md).
