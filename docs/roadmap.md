# Roadmap

Deen is built in phases, each ending in something that works and is tested. Phases 0 and 1 are done; phase 2 is built except audio, notifications and the store builds (see below).

| Phase | Scope | Exit criterion | State |
|---|---|---|---|
| 0 | Sources and licenses | every dataset registered with a verdict and evidence; packer enforces the gate | done (open permission requests in [data-licenses.md](data-licenses.md)) |
| 1 | `deen-core` (prayer, qibla), pack format and packer, Quran base pack, conformance vectors | prayer times match the reference to the second on 280 vectors, qibla on 68; the real Quran pack builds and verifies; tests green | done |
| 2 | App v1: Flutter shell, FFI bridge, Quran text and audio, prayer times with adhan notifications, qibla, ar/fr/en, optional Feeef sign-in | works in airplane mode; cold start under 1 s on a mid-range Android phone | in progress: onboarding, Quran reader, search, prayer times, qibla, settings and About are built and tested; macOS builds. Audio, notifications, live compass, the Feeef browser redirect and iOS/Android wiring are open |
| 3 | Hadith and Tafsir packs, download manager, search, grade badges | counts verified; search under 50 ms | |
| 4 | MCP server and public docs | works from Claude Desktop and from Feeef Cloud | |
| 5 | AI chat grounded in the packs, with citations | zero fabricated references; refuses to issue rulings | |
| 6 | Mosques from OSM country packs, nearest and bearing, then offline map | Algeria pack under 3 MB, query under 5 ms | |
| 7 | Polish: mushaf pages, word by word, tajweed, widgets, opt-in sync, community corrections | by demand | |

## Known gaps in what is built

- **App.** Screens are verified by widget tests and rendered screenshots (`docs/screenshots`), not yet on a
  physical phone; cold start has not been measured. The Feeef sign-in needs a registered OAuth client and a
  browser/redirect handler per platform. There is no live compass sensor yet (the dial and alignment logic are
  built and tested with a fake heading stream). Arabic city names exist for about 42% of the bundled places;
  the rest fall back to English.
- **No Hijri date** is shown: the core has no calendar yet, and sighting differs by country (Algeria follows
  its own announcement).

- **Algerian method parameters.** Fajr 18 and Isha 17 are corroborated by one aggregator; the ministry's fixed
  minute adjustments are not sourced. Labeled as unverified; do not present as official.
- **Moonsighting Committee method** is not supported (it needs a lookup table we have not licensed).
- **Hijri calendar** is not implemented (Umm al-Qura data or an astronomical algorithm is still to be chosen).
- **Raw Tanzil text in CI.** The Tanzil download needs a person to accept its terms, so the end-to-end pack
  job runs only where a maintainer supplied the file.
- **No scholar reviewer yet** ([GOVERNANCE.md](../GOVERNANCE.md)); user-facing religious features stay marked
  "preview" until there is one.
