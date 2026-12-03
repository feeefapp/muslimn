# Roadmap

Muslimn is built in phases, each ending in something that works and is tested. Phases 0 and 1 are done; phase 2 is built except audio and the store builds; phase 4 is built as a stdio server (see below).

| Phase | Scope | Exit criterion | State |
|---|---|---|---|
| 0 | Sources and licenses | every dataset registered with a verdict and evidence; packer enforces the gate | done (open permission requests in [data-licenses.md](data-licenses.md)) |
| 1 | `muslimn-core` (prayer, qibla), pack format and packer, Quran base pack, conformance vectors | prayer times match the reference to the second on 280 vectors, qibla on 68; the real Quran pack builds and verifies; tests green | done |
| 2 | App v1: Flutter shell, FFI bridge, Quran text and audio, prayer times with adhan notifications, qibla, ar/fr/en, optional Feeef sign-in | works in airplane mode; cold start under 1 s on a mid-range Android phone | in progress: onboarding, Quran reader, search, prayer times with [reminders](notifications.md), the Hijri date, qibla with a [live compass](compass.md), settings and About are built and tested; macOS builds. An Android runner builds and runs on an emulator (reminders fire, the pack verifies, the first-launch splash, the app icon); the iOS runner is written but unbuilt on this machine. Audio and the Feeef browser redirect are open. macOS also has a [menu bar item](menu-bar.md) with a panel, and can open at login |
| 3 | Hadith and Tafsir packs, download manager, search, grade badges | counts verified; search under 50 ms | |
| 4 | MCP server and public docs | works from Claude Desktop and from Feeef Cloud | in progress: the stdio MCP server is built and tested ([mcp.md](mcp.md): eight read-only tools, signed pack verified before use). Not yet driven by a real Claude Desktop session, no hosted variant for Feeef Cloud, public docs site open |
| 5 | AI chat grounded in the packs, with citations | zero fabricated references; refuses to issue rulings | |
| 6 | Mosques from OSM country packs, nearest and bearing, then offline map | Algeria pack under 3 MB, query under 5 ms | |
| 7 | Polish: mushaf pages, word by word, tajweed, widgets, opt-in sync, community corrections | by demand | |

## Known gaps in what is built

- **App.** Screens are verified by widget tests and rendered screenshots (`docs/screenshots`), plus a run on an
  Android emulator (`20-*`). Not yet on a physical phone or in the iOS Simulator: iOS needs its platform
  installed in Xcode before `flutter build ios` works. Reminders are seen firing on the Android emulator
  ([notifications.md](notifications.md)); the compass sensor needs hardware ([compass.md](compass.md)). Cold start
  is measured on a Mac and an Android emulator ([performance.md](performance.md)). The Feeef sign-in needs a registered OAuth client and a
  browser/redirect handler per platform. Arabic city names exist for 65% of the bundled places and 93% of the Algerian ones (GeoNames plus Wikidata);
  the rest fall back to the Latin name.
- **The Hijri date is a rule, not an announcement** ([hijri.md](hijri.md)): it can differ by a day from a
  country's announcement, and the person can shift it by up to two days. No sighted-calendar data yet.

- **Algerian method parameters.** Fajr 18 and Isha 17 are corroborated by one aggregator; the ministry's fixed
  minute adjustments are not sourced. Labeled as unverified; do not present as official.
- **Moonsighting Committee method** is not supported (it needs a lookup table we have not licensed).
- **Raw Tanzil text in CI.** The Tanzil download needs a person to accept its terms, so the end-to-end pack
  job runs only where a maintainer supplied the file.
- **No scholar reviewer yet** ([GOVERNANCE.md](../GOVERNANCE.md)); user-facing religious features stay marked
  "preview" until there is one.
