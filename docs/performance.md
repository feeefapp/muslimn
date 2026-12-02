# Performance

## Startup

What Deen adds before the first screen is `Bootstrap.run`: open the Rust core, install or open the base pack,
load the city list and the settings. Measured by `app/test/startup_test.dart` against the real bridge and the
real 114-surah pack, with the bridge built `--release`:

| | Apple-silicon Mac |
|---|---|
| First launch (installs the pack: copy, hash, signature) | about 680 ms |
| Every later launch (opens the installed pack) | about 17 ms (11 to 28 over five runs) |

Reproduce:

```bash
cargo build -p deen-bridge --release --features dev-key
cd app && DEEN_BRIDGE_LIB=$PWD/../target/release/libdeen_bridge.dylib flutter test test/startup_test.dart
```

The test also runs in the normal suite with the debug bridge and a loose bound (2 s), so a gross regression
fails CI; the numbers above are what it prints with the optimized bridge.

## What is not measured

The roadmap's target is a cold start under 1 s on a mid-range Android phone. This is **not** measured: there
is no Android project yet, and a desktop number says nothing about a phone. Expect the first launch to be
several times slower on a phone; it happens once. Two things follow:

- The first launch runs `Bootstrap.run` before `runApp`, so a slow phone shows a blank frame for that time. A
  native launch screen (or a first frame drawn before the pack install) is the fix once the runners exist.
- Measure on a real device in profile mode with `flutter run --profile --trace-startup` and record the numbers
  here.

## Other budgets in the repo

Quran search and the prayer and Hijri calls run in well under a millisecond each (see the bridge notes in
[bridge.md](bridge.md)); the Hadith search target of 50 ms belongs to phase 3.
