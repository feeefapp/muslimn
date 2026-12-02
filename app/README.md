# Deen app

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
cd .. && cargo build -p deen-bridge --features dev-key && cd app
flutter run -d macos         # the Xcode phase "Bundle Deen bridge" builds and embeds the Rust library
```

Debug builds trust the public development key, so they accept the dev-signed pack. Release builds do not:
they need `--dart-define=DEEN_PACK_KEYS=<release public key>` and a pack signed with the matching key
([releasing.md](../docs/releasing.md)).

## Test

```bash
make -C .. app-test          # analyze + the whole suite
cd .. && cargo build -p deen-bridge --features dev-key && cd app && flutter test test/data_test.dart   # one file
```

The suite uses the real bridge, the real pack and the real city list. Only the clock and the Feeef account are
faked. `test/screenshots/` renders every screen to `../docs/screenshots` (set `DEEN_SHOT_DIR` to write
elsewhere), so the pictures in the docs always come from the code. They are rendered by the test harness,
not captured from a device.

## Layout

```
lib/main.dart            start: open the support directory, bootstrap, run the app
lib/src/app/             Bootstrap (trust keys, pack install, settings), Services, DeenApp
lib/src/engine/          the FFI call; the only place that imports dart:ffi
lib/src/data/            repositories over the bridge, places, settings, models
lib/src/ui/              DeenKit (kit theme + Deen type), DeenStack navigation, formatting, drawings
lib/src/features/        onboarding, quran, search, prayer, qibla, settings, places
lib/l10n/                ar, fr, en strings (gen-l10n)
assets/places.json       GeoNames-derived city list (CC BY 4.0; credited in About)
assets/packs/            the base pack the app installs on first launch (not committed)
test/                    unit and widget tests, plus test/screenshots
```

## Rules for changes

- Every user-visible string goes in all three `.arb` files. Never type Quran or hadith text in code or tests:
  it comes from the pack.
- Numbers, dates, angles and times go through `DeenFormat` (`context.degrees`, `context.clock`, `deen.digits`)
  so numerals and bidi stay correct.
- Look at the screenshot before you open a pull request: light and dark, Arabic and Latin.
