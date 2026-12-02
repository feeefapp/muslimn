# مسلمٌ (Deen)

The app is called **مسلمٌ** ("a Muslim", written with tanwin; its mark is the letter مٌ). The repository, packages and crates keep the working name `deen`.

An open-source, **offline-first** Quran, Hadith and Tafsir app with prayer times, qibla and the nearest
mosque. It follows the Qur'an and the Sunnah of the Prophet ﷺ as understood by the Salaf, and it works with
no network at all once its content is on the device.

> **Status: phase 2, the app is built and under test.** The Rust core, the content-pack format and the Quran base pack are done; the Flutter app (Quran reader and search, prayer times with reminders, Hijri date, qibla with a live compass, settings, ar/fr/en, light and dark) builds on macOS and Android. iOS, audio and a public release are still open. See [Roadmap](#roadmap) and [screenshots](docs/screenshots/README.md).

## Principles

1. **Offline first.** Every feature a person uses daily (reading, search, prayer times, qibla, reminders)
   runs from files on the device. Network is only for downloading content and optional sync, never required
   to open the app.
2. **Content you can trust.** Text is shipped verbatim from sources whose license allows it, pinned by hash,
   and checked against known counts on every build. Every pack is signed. See
   [docs/data-licenses.md](docs/data-licenses.md).
3. **Small and fast.** The Quran base pack is 0.7 MB to download and opens in milliseconds. Search takes
   well under 50 ms. No server is needed for any of it.
4. **One core, many shells.** All logic lives in pure Rust (`deen-core`) that compiles for mobile, desktop
   and WebAssembly. UI shells stay thin.
5. **No account needed.** Signing in with a Feeef account is optional and never gates a feature
   ([docs/identity.md](docs/identity.md)).
6. **Honest about uncertainty.** Where a ruling, a calculation or a data source is unverified we say so in
   the code, the docs and the UI. Nothing here is a fatwa.

## What works today

| Area | State |
|---|---|
| Prayer times | 12 calculation methods (including Algeria), Standard/Hanafi asr, high-latitude rules, rounding, sunnah times. Matches [adhan](https://github.com/batoulapps/adhan-js) to the second on 280 vectors ([conformance/](conformance)). |
| Qibla | Great-circle bearing and distance to the Kaaba; magnetic declination from the WMM2025 model, checked against NOAA's own test values. |
| Quran base pack | 114 surahs, 6,236 ayat with juz, hizb quarter, mushaf page and sajdah data; Arabic full-text search; signed, reproducible, verified on install. |
| Packer | `deen-packer` fetches pinned sources, enforces the license gate and integrity checks, builds and signs packs. |
| Design | Hairline icon set (70 icons, 8 KB) and thin type (Deen Sans, Amiri Quran) in [design/](design). |

Not built yet: Hadith and Tafsir packs, translations, audio, mosque finder, the AI assistant. The app is built
for macOS; iOS and Android projects are next. They are planned in [docs/roadmap.md](docs/roadmap.md).

## Repository layout

| Path | What |
|---|---|
| `core/deen-core` | Pure computation, no I/O: prayer times, qibla, calendar, magnetic model, Arabic text normalization. |
| `core/deen-pack` | The pack format: SQLite schema, manifest, ed25519 signing, search, atomic install. |
| `packer` | `deen-packer` CLI that builds packs from `data/sources.json`. |
| `data` | Source registry (`sources.json` + schema), pack recipes. Raw downloads go in `data/raw` (git-ignored). |
| `conformance` | Reference vectors from independent implementations and the tools that generate them. |
| `design` | Fonts, icon font, tokens, specimen. |
| `docs` | Architecture, decision records, data licenses, identity, releasing. |

## Quick start

You need the Rust toolchain pinned in `rust-toolchain.toml` (rustup installs it on first use).

```bash
cargo test --workspace            # unit, conformance and pack round-trip tests
cargo clippy --workspace --all-targets -- -D warnings
cargo deny check                  # licenses, advisories, bans
```

Build the Quran base pack from the pinned sources:

```bash
cargo run -p deen-packer -- check-sources          # license report
cargo run -p deen-packer -- fetch                  # verify / download raw data (see CONTRIBUTING)
cargo run -p deen-packer -- build-base --dev-key --out out/base
cargo run -p deen-packer -- verify --dev-key out/base
```

`--dev-key` signs with a **public** development key; such packs are for testing only. Release packs are
signed offline ([docs/releasing.md](docs/releasing.md)).

`make help` lists the same commands as short targets.

## Roadmap

| Phase | Scope | State |
|---|---|---|
| 0 | Sources and licenses | done |
| 1 | `deen-core` (prayer, qibla), pack format and packer, Quran base pack, conformance vectors | done |
| 2 | App v1: Quran text and audio, prayer times and adhan, qibla, ar/fr/en | next |
| 3 | Hadith and Tafsir packs | |
| 4 | MCP server | |
| 5 | AI chat with citations | |
| 6 | Mosques and offline maps | |
| 7 | Mushaf pages, word by word, tajweed, widgets, opt-in sync | |

The full table with exit criteria and the known gaps is [docs/roadmap.md](docs/roadmap.md).

## Contributing

Contributions are welcome and the bar is explicit: read [CONTRIBUTING.md](CONTRIBUTING.md) first. Religious
content (texts, translations, hadith grading, rulings) has its own, stricter rules there. Report security
problems as described in [SECURITY.md](SECURITY.md). Everyone taking part follows the
[Code of Conduct](CODE_OF_CONDUCT.md).

## License

Code: [MIT](LICENSE-MIT) or [Apache-2.0](LICENSE-APACHE), at your option. **Content and fonts keep their own
licenses**; they are listed in [THIRD_PARTY.md](THIRD_PARTY.md) and
[docs/data-licenses.md](docs/data-licenses.md). In particular the Quran text is distributed verbatim under
the Tanzil terms and must not be modified.
