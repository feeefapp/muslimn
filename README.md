# مسلمٌ (Muslimn)

[![CI](https://github.com/feeefapp/muslimn/actions/workflows/ci.yml/badge.svg)](https://github.com/feeefapp/muslimn/actions/workflows/ci.yml)
[![License: MIT OR Apache-2.0](https://img.shields.io/badge/license-MIT%20OR%20Apache--2.0-blue.svg)](#license)

An open-source, **offline-first** Quran, prayer times and qibla app, in Arabic, French and English. It
follows the Qur'an and the Sunnah of the Prophet ﷺ as understood by the Salaf, and once its content is on
the device everything but recitation audio works with no network (audio streams from EveryAyah.com, or
plays offline once downloaded).

<p align="center">
  <img src="docs/screenshots/hero-phones.png" alt="Today with the next prayer over a sunset minaret, the same screen at night in Arabic, the Quran reader, and the qibla compass" width="900">
</p>

The app is called **مسلمٌ** ("a Muslim", written with tanwin; its mark is the letter مٌ). The repository is
`muslimn`; the packages and crates keep the working name `muslimn`.

## Download

Website: <https://muslimn.apps.feeef.dev> · [Privacy policy](https://muslimn.apps.feeef.dev/privacy/) ([docs/website.md](docs/website.md))

**macOS (12 or later, Apple silicon and Intel):** get the latest DMG from
[Releases](https://github.com/feeefapp/muslimn/releases/latest), open it and drag the app to Applications.

> The app is signed with a Developer ID and **notarized by Apple**, so it opens normally. Check the download
> against `SHA256SUMS.txt` on the release page.

**Android (8 or later):** get `Muslimn-<version>-android.apk` from the same page (signed with the project's upload key, not from a store yet). iOS is on TestFlight (internal testing); you can also build it from source (see
[Build from source](#build-from-source)). There is no store release yet.

## What it does

- **Quran.** 114 surahs, 6,236 ayat in the Uthmani script with juz, hizb, mushaf page and sajdah data, a
  reader (by page or by surah) with adjustable text size, bookmarks, and Arabic full-text search that finds
  results in well under 50 ms.
- **Prayer times.** 12 calculation methods (including the Algerian Ministry of Religious Affairs), Standard
  or Hanafi asr, high-latitude rules, the Hijri date, and reminders that fire on the minute, even when the app
  is closed. Matches [adhan](https://github.com/batoulapps/adhan-js) to the second on 280 reference vectors.
- **Qibla.** A live compass using the magnetic declination from WMM2025, with the distance to the Kaaba.
- **A look of its own.** A photograph that follows the prayer phase (dawn to night) fades into the page, thin
  type (Deen Sans, Amiri Quran) and a hairline icon set, in light and dark.
- **On the Mac, in the menu bar.** The next prayer and the time left sit beside the مٌ icon; a click opens a
  panel with the day's times, drawn by the same Flutter code. It can open at login (quietly, straight into the
  menu bar) and can hide its Dock icon. See [docs/menu-bar.md](docs/menu-bar.md).
- **No account needed.** Signing in with a Feeef account is optional and never gates a feature
  ([docs/identity.md](docs/identity.md)).

<p align="center">
  <img src="docs/screenshots/hero-macos.png" alt="The macOS menu bar panel in English and light, and in Arabic and dark" width="560">
</p>

More screens, in all three languages and both themes, are in the [screenshot gallery](docs/screenshots/README.md).

Not built yet: Hadith and Tafsir packs, translations, audio, mosque finder, an assistant. See the
[roadmap](#roadmap).

## Principles

1. **Offline first.** Every feature a person uses daily (reading, search, prayer times, qibla, reminders)
   runs from files on the device. Network is only for downloading content and optional sync, never required
   to open the app.
2. **Content you can trust.** Text is shipped verbatim from sources whose license allows it, pinned by hash,
   and checked against known counts on every build. Every pack is signed with a release key the app trusts.
   See [docs/data-licenses.md](docs/data-licenses.md).
3. **Small and fast.** The Quran base pack is 0.7 MB to download and opens in milliseconds. No server is
   needed for any of it.
4. **One core, many shells.** All logic lives in pure Rust (`muslimn-core`) that compiles for mobile, desktop
   and WebAssembly. The Flutter app is a thin shell over it through a two-function C ABI
   ([docs/bridge.md](docs/bridge.md)).
5. **Honest about uncertainty.** Where a ruling, a calculation or a data source is unverified we say so in
   the code, the docs and the UI. Nothing here is a fatwa.

## Build from source

You need the Rust toolchain pinned in `rust-toolchain.toml` (rustup installs it on first use).

```bash
cargo test --workspace            # unit, conformance and pack round-trip tests
cargo clippy --workspace --all-targets -- -D warnings
cargo deny check                  # licenses, advisories, bans
```

Build and verify the Quran base pack from the pinned sources (the Tanzil text must be placed by hand, its
terms ask you to accept them first; see [CONTRIBUTING.md](CONTRIBUTING.md)):

```bash
cargo run -p muslimn-packer -- fetch                  # verify / download raw data
make app-pack                                      # dev-signed pack, bundled for local runs only
```

Run the app (Flutter 3.50):

```bash
cd app && flutter pub get && flutter run -d macos
```

The UI kit [`feeef_ui`](https://github.com/feeefapp/ui) is a git dependency pinned in `app/pubspec.lock`
([ADR 0007](docs/adr/0007-feeef-ui-kit.md)); `flutter pub get` fetches it. The app also needs the content pack,
and the Tanzil text has to be placed by hand, so a fresh clone builds the Rust core, the packer and the
conformance tests first. `make help` lists the short targets.

Debug builds trust a **public** development key, so a pack made with `--dev-key` runs only there. Release
builds trust the keys in [`core/muslimn-pack/release_keys.json`](core/muslimn-pack/release_keys.json) and nothing
else; release packs are signed offline ([docs/releasing.md](docs/releasing.md)). To make the macOS release
(universal app, Developer ID, DMG): `scripts/release-macos.sh <signed-pack-dir>`.

## Repository layout

| Path | What |
|---|---|
| `app` | The Flutter app: macOS (with the menu bar panel), Android, iOS. Screens, reminders, the bridge to the core. |
| `core/muslimn-core` | Pure computation, no I/O: prayer times, qibla, calendar, magnetic model, Arabic text normalization. |
| `core/muslimn-pack` | The pack format: SQLite schema, manifest, ed25519 signing, search, atomic install. |
| `core/muslimn-bridge` | The C ABI the Flutter app calls (JSON-RPC over two functions). |
| `mcp/muslimn-mcp` | The MCP server (stdio): Quran lookup and search, prayer times, qibla, Hijri date for AI assistants. |
| `packer` | `muslimn-packer` CLI that builds packs from `data/sources.json`. |
| `data` | Source registry (`sources.json` + schema), pack recipes. Raw downloads go in `data/raw` (git-ignored). |
| `conformance` | Reference vectors from independent implementations and the tools that generate them. |
| `design` | Fonts, icon font, app icon, tokens, specimen. |
| `scripts` | Release tooling. |
| `site` | The website and privacy policy (static, nginx), built by `site/build.py`. |
| `docs` | Architecture, decision records, data licenses, identity, releasing, screenshots. |

## Roadmap

| Phase | Scope | State |
|---|---|---|
| 0 | Sources and licenses | done |
| 1 | `muslimn-core` (prayer, qibla), pack format and packer, Quran base pack, conformance vectors | done |
| 2 | App v1: Quran text, prayer times and reminders, qibla, ar/fr/en | built; macOS preview released, Android in Play review, iOS on TestFlight, audio open |
| 3 | Hadith and Tafsir packs | |
| 4 | MCP server | built, stdio only ([docs/mcp.md](docs/mcp.md)); no hosted variant yet |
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
the Tanzil terms and must not be modified. The photographs on the Today screen are from Unsplash and are
credited in the app's About screen.
