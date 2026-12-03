# Performance

## Startup

What Muslimn adds before the first screen is `Bootstrap.run`: open the Rust core, install or open the base pack,
load the city list and the settings. Measured by `app/test/startup_test.dart` against the real bridge and the
real 114-surah pack, with the bridge built `--release`:

| | Apple-silicon Mac |
|---|---|
| First launch (installs the pack: copy, hash, signature) | about 680 ms |
| Every later launch (opens the installed pack) | about 17 ms (11 to 28 over five runs) |

Reproduce:

```bash
cargo build -p muslimn-bridge --release --features dev-key
cd app && MUSLIMN_BRIDGE_LIB=$PWD/../target/release/libmuslimn_bridge.dylib flutter test test/startup_test.dart
```

The test also runs in the normal suite with the debug bridge and a loose bound (2 s), so a gross regression
fails CI; the numbers above are what it prints with the optimized bridge.

## What is measured on Android, and what is not

The roadmap's target is a cold start under 1 s on a mid-range Android phone. That is **not** measured. The one
Android number so far is from an emulator (API 34, arm64, a debug build, so Dart runs in the JIT):
`adb shell am start -W` reports 1.6 s from launch to the first frame (three cold starts: 1.75, 1.58, 1.56 s)
and 1.7 s on a first launch after clearing the data. A debug build on an emulator says little about a release
build on a phone, and Choreographer logs skipped frames on it that a release build would not.

The first launch used to show a blank frame while `Bootstrap.run` opened the core and installed the Quran
pack. `MuslimnBoot` (`app/lib/src/app/boot.dart`) now draws a splash first, and the work starts after it.

Still to do: measure a release build on a real mid-range phone with `flutter run --profile --trace-startup`
and record the numbers here.

## Other budgets in the repo

Quran search and the prayer and Hijri calls run in well under a millisecond each (see the bridge notes in
[bridge.md](bridge.md)); the Hadith search target of 50 ms belongs to phase 3.
