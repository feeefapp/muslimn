# Architecture

Muslimn is a Rust core with thin UI shells. The core never touches the network, the clock, the disk or the
operating system; shells and the pack crate do that and hand the core plain values.

```
              ┌─────────────────────────── shells (later phases) ───────────────────────────┐
              │  Flutter app (FFI bridge)      Web / PWA (wasm)       CLI / MCP server (AI)  │
              └───────────────┬─────────────────────────┬──────────────────────┬────────────┘
                              │                         │                      │
                    ┌─────────▼──────────┐    ┌─────────▼──────────┐           │
                    │     muslimn-core      │    │     muslimn-pack      │◄──────────┘
                    │ pure computation   │    │ SQLite + manifest  │   reads packs, search
                    │ prayer · qibla     │    │ ed25519 verify     │
                    │ calendar · WMM     │    │ atomic install     │
                    │ Arabic text norm.  │◄───┤ (uses text norm.)  │
                    └────────────────────┘    └─────────▲──────────┘
                                                        │ build feature
                                              ┌─────────┴──────────┐      data/sources.json
                                              │    muslimn-packer     │◄──── (license gate, hash pins)
                                              │ fetch · assemble · │      data/packs.json (recipe)
                                              │ check · sign       │
                                              └────────────────────┘
```

## Crates

| Crate | Responsibility | I/O | Notes |
|---|---|---|---|
| `muslimn-core` | Prayer times, qibla, calendar, magnetic declination, Arabic normalization | none | Compiles for wasm and mobile; `unsafe` is forbidden; deterministic. |
| `muslimn-pack` | Pack format: schema, manifest, signature, reader, search, install; optional `build` feature to write packs | files, SQLite | Bundled SQLite with FTS5; the `build` feature is not compiled into apps. |
| `muslimn-packer` | CLI that turns pinned raw datasets into signed packs | files, network (downloads only) | Enforces the license gate and the integrity checks. Never shipped in an app. |
| `muslimn-bridge` | The C ABI for UI shells: one JSON request in, one JSON answer out | holds open packs and trusted keys | The only crate allowed `unsafe` (pointer handling in `ffi.rs`), so the rest stays `forbid(unsafe_code)`. Protocol in [bridge.md](bridge.md). |

Planned, not built: `muslimn-wasm`. (The reminder planner turned out to live in the app, which owns the platform's notification API: [notifications.md](notifications.md).) The split and its reasons
are in [ADR 0001](adr/0001-crate-split.md).

## The app

`app/` is a Flutter shell with no Material or Cupertino: `WidgetsApp` plus the Feeef UI kit (`feeef_ui`: glass
containers, tab view, navigation stack, lists, sheets), with Muslimn's own type, thin icons and drawings on top
(decisions in [ADR 0006](adr/0006-app-stack.md) and [ADR 0007](adr/0007-feeef-ui-kit.md)). Layers, top to bottom:

| Layer | Where | Rule |
|---|---|---|
| Features | `lib/src/features/` | One folder per screen group (onboarding, quran, search, prayer, qibla, settings, places). Screens read `Services` and settings; they never touch the bridge. |
| UI | `lib/src/ui/` | `MuslimnKit` (kit theme and strings, Muslimn type and numerals), `MuslimnStack` navigation, formatting, the emblem and marker drawings. Light and dark, ar/fr/en, RTL. |
| Data | `lib/src/data/` | Repositories over the bridge, places, settings. Plain Dart models. |
| Engine | `lib/src/engine/` | The FFI call and its exception type. Nothing else imports `dart:ffi`. |
| App | `lib/src/app/` | `Bootstrap` (trust keys, install or open the bundled pack, load settings), `Services`, `MuslimnApp`. |

First launch installs the base pack bundled in `assets/packs/` (verified like any download); later launches
open the installed copy, and a newer bundled version replaces it. Everything works offline from then on.

## Determinism

`muslimn-core` functions are pure: same inputs, same output, on every platform. Instants are `i64` Unix
seconds in UTC. Floating-point results are produced by the same formulas as the reference implementation and
compared to it to within one second (see `conformance/`). Rounding is a caller option, applied last.

## Packs

A pack is a directory of four files:

| File | Purpose |
|---|---|
| `<id>.db` | SQLite database, read-only at runtime |
| `<id>.db.zst` | zstd-compressed download of the same database |
| `manifest.json` | id, kind, version, schema, counts, sources and their licenses, size and sha256 of both files |
| `manifest.sig` | ed25519 signature over the exact bytes of `manifest.json`, with the signing key id |

Properties:

- **Reproducible.** Same sources and tool versions give byte-identical output (fixed page size, `VACUUM`,
  no timestamps, sorted keys). CI builds twice and compares.
- **Verified before use.** `Pack::open` checks signature, size and the full database sha256; `open_quick`
  skips the rehash for fast startup after the pack was verified at install.
- **Installed atomically.** Verify signature → check the download hash → decompress to a staging directory
  with a size cap taken from the signed manifest → check the database hash → rename into place, keeping the
  previous version until the swap succeeds. An interrupted install leaves the old pack usable. A pack older
  than the installed one is refused unless the caller opts in.
- **Verbatim text.** `ayah.text` is the upstream text byte for byte; the full-text index
  (`ayah_fts`) is built over a separate normalized column and stores no text of its own.

### Base pack schema (version 1)

`meta(key, value)`, `surah(id, name_ar, name_translit, name_meaning, place, revelation_order, ayah_count)`,
`ayah(surah, number, ordinal, juz, hizb_quarter, page, sajdah, text, text_norm)` and the FTS5 table
`ayah_fts` (`unicode61 remove_diacritics 2`). `application_id` is `0x4445454E` ("MUSLIMN"), `user_version` is the
schema version; the reader refuses versions it does not know. The definition is
`core/muslimn-pack/src/schema.rs`.

### Search

Queries are normalized (diacritics and Quranic marks dropped; alef, yeh, teh marbuta and hamza variants
folded; Arabic-Indic digits to ASCII) and every token is quoted before it reaches FTS5, so user input cannot
inject query syntax. Options: prefix match on the last word (search-as-you-type) and exact phrase.
References like `quran:2:255` or `quran:2:255-257` parse with `AyahRange::parse`.

## Trust

```
 release key (offline) ──signs──► manifest.json ──pins sha256/size──► base.db.zst, base.db
        ▲                                                                   │
 public key compiled into the app ──verifies signature──► app ──installs────┘
```

- The app trusts only the **release public keys** compiled into it. A pack signed with anything else,
  including the public development key used in tests, is rejected.
- The signature covers the manifest; the manifest pins the data. Replacing any file, or the manifest,
  breaks the chain.
- The secret key never lives in CI or on a developer laptop; see [releasing.md](releasing.md).
- The raw sources are pinned by sha256 in `data/sources.json`, and the assembled Quran text by a digest of
  every ayah (`integrity.ayat_text_sha256`). An upstream change cannot slip into a build unnoticed.

## Quran integrity checks

The packer refuses to build unless all of these hold (see `packer/src/integrity.rs`): 114 surahs and 6,236
ayat; per-surah ayah counts equal the reference table; juz, hizb quarters and pages are monotonic with no
gaps and start where the tradition says (all 30 juz start positions are checked); exactly 15 sajdah ayat
including 41:38; no stray markup or Latin characters in the text; five spot-check ayat match known wording;
and the text digest equals the pinned digest.

**Basmala.** Tanzil prefixes the basmala to ayah 1 of every surah except 1 and 9. The packer strips it so
an ayah's text is the ayah (the basmala is stored once, in `meta`, and is ayah 1 of al-Fatiha). Tanzil
spells the basmala of surahs 95 and 97 with a stray shadda on the ba; that exact variant is accepted for
those two surahs only, and any other deviation fails the build ([ADR 0004](adr/0004-quran-text-handling.md)).

## Time and location

The core takes a `Date` (proleptic Gregorian, 1583–9999), `Coordinates` (validated) and a parameter set, and
returns UTC instants. Converting to local time, daylight saving and time zones is the shell's job (the
platform has the correct tz database). Polar day and night return `Error::PolarDayOrNight` rather than
invented times; high-latitude rules cover the in-between cases.

## Optional account

Signing in with a Feeef account is optional, handled entirely in the shell, and never required for any
feature. See [identity.md](identity.md) and [ADR 0003](adr/0003-optional-feeef-sign-in.md).

## Testing strategy

| Layer | How |
|---|---|
| Algorithms | Unit tests plus conformance vectors from independent implementations (adhan for prayer and qibla, NOAA for the magnetic model). |
| Pack format | Round-trip, determinism, and tamper tests: bad signature, wrong key, swapped database, corrupt or oversize download, interrupted install, downgrade. |
| Data | The packer's integrity checks run on every build; `packer/tests/real_base_pack.rs` builds the real pack and asks it real questions, including search latency. |
| Supply chain | `cargo deny` (advisories, licenses, bans, sources), `Cargo.lock` committed, `--locked` in CI. |
| Design assets | `make design` rebuilds the icon font and fonts and fails on any byte difference. |
