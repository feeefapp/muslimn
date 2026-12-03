# The bridge

`muslimn-bridge` is the C ABI the Flutter shell uses to reach `muslimn-core` and `muslimn-pack`. It is the only crate
in the workspace allowed `unsafe`, and only for pointer handling in `ffi.rs`; everything else in it is safe
Rust behind one function, `call`.

## Protocol

Two exported functions:

| Symbol | Meaning |
|---|---|
| `muslimn_call(request: *const c_char) -> *mut c_char` | Takes a UTF-8 JSON request, returns a UTF-8 JSON answer. |
| `muslimn_free(answer: *mut c_char)` | Frees an answer returned by `muslimn_call`. Call it exactly once per answer. |

```text
request   {"method": "qibla.compute", "params": {"latitude": 36.75, "longitude": 3.06, "date": "2026-12-02"}}
success   {"ok": {"bearing_deg": 105.41, ...}}
failure   {"error": {"code": "polar", "message": "..."}}
```

`code` is stable and meant for the shell's logic; `message` is for logs. A bug inside a handler comes back as
the `internal` code, never as a crash. Calls may come from any thread; the bridge keeps its small state (the
trusted keys and the open packs) behind a mutex.

Why JSON and not generated bindings: the surface is about twenty calls, each takes well under a
millisecond, the same protocol works from Dart, Swift, Kotlin, a browser worker or a test, and there is no
code generator to keep in sync. The Dart side is [`app/lib/src/engine/engine.dart`](../app/lib/src/engine/engine.dart).

## Methods

| Method | Params | Answer |
|---|---|---|
| `version` | none | core and bridge versions |
| `trust.configure` | `keys` (list of public keys), `dev` (trust the public development key; refused unless the library was built with the `dev-key` feature) | `{trusted_keys}` |
| `pack.install` | `download` (the pack file), `manifest`, `signature` (paths), `root`, optional `allow_downgrade` | `{dir}`; atomic, signature-verified, refuses downgrades unless allowed |
| `pack.open` | `dir`, optional `quick` (skip the full hash check) | the manifest; the pack is then addressable by its id |
| `pack.info` | optional `pack` (default `base`) | manifest, basmala, license notice |
| `quran.surahs` | optional `pack` | the 114 surahs |
| `quran.surah` | `surah`, optional `pack` | one surah with its ayat |
| `quran.ayah` | `surah`, `number`, optional `pack` | one ayah |
| `quran.resolve` | `reference` (such as `2:255`), optional `pack` | the ayah |
| `quran.page` / `quran.juz` | `page` / `juz`, optional `pack` | the ayat of a mushaf page or a juz |
| `quran.search` | `query`, optional `limit`, `prefix`, `phrase`, `pack` | list of `{ayah, rank, spans}`; `spans` are the matched character ranges, for highlighting |
| `edition.entry` | `pack`, `surah`, `number` | the translation or tafsir text that covers that ayah (`{surah, first_ayah, last_ayah, text, footnotes}`), or `null` |
| `edition.surah` | `pack`, `surah` | every entry of the edition for that surah |
| `edition.search` | `pack`, `query`, optional `limit`, `prefix`, `phrase` | list of `{entry, rank, spans}` |
| `prayer.methods` | none | the supported calculation methods and their parameters |
| `prayer.times` | `latitude`, `longitude`, `date`, then `method` with optional `adjustments` and `asr`, or a full `params` | `{today, tomorrow, sunnah}`: UTC instants, plus the middle and last third of the night |
| `hijri.from_gregorian` | `date`, optional `adjust` (days, -2..2) | `{year, month, day, basis}`; `basis` is `tabular_civil`: a rule that can differ from a country's announcement by a day |
| `qibla.compute` | `latitude`, `longitude`, `date` | bearing, distance, magnetic declination and magnetic bearing |
| `text.normalize` | `text` | Arabic text with marks, tatweel and letter variants folded, as search does |

The exact parameter and answer shapes live in `core/muslimn-bridge/src/api.rs`.

## Where the library goes

| Place | How it is found |
|---|---|
| macOS app | `Contents/Frameworks/libmuslimn_bridge.dylib`, copied and signed by the Xcode phase *Bundle Muslimn bridge* ([`bundle_bridge.sh`](../app/macos/scripts/bundle_bridge.sh)). The sandbox forbids loading it from anywhere else. |
| Tests and `flutter run` on a dev machine | `MUSLIMN_BRIDGE_LIB`, else `target/{debug,release}` found by walking up from the working directory. Build it with `cargo build -p muslimn-bridge --features dev-key`. |

Debug builds trust the public development key so they accept the dev-signed pack that `make app-pack` bundles.
Release builds are compiled without it and verify against the release key only.
