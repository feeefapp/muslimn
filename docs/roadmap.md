# Roadmap

Deen is built in phases, each ending in something that works and is tested. Phases 0 and 1 are done; phase 2 is built except audio and the store builds (see below).

| Phase | Scope | Exit criterion | State |
|---|---|---|---|
| 0 | Sources and licenses | every dataset registered with a verdict and evidence; packer enforces the gate | done (open permission requests in [data-licenses.md](data-licenses.md)) |
| 1 | `deen-core` (prayer, qibla), pack format and packer, Quran base pack, conformance vectors | prayer times match the reference to the second on 280 vectors, qibla on 68; the real Quran pack builds and verifies; tests green | done |
| 2 | App v1: Flutter shell, FFI bridge, Quran text and audio, prayer times with adhan notifications, qibla, ar/fr/en, optional Feeef sign-in | works in airplane mode; cold start under 1 s on a mid-range Android phone | in progress: onboarding, Quran reader, search, prayer times with [reminders](notifications.md), the Hijri date, qibla with a [live compass](compass.md), settings and About are built and tested; macOS builds. Audio, the Feeef browser redirect and iOS/Android wiring are open |
| 3 | Hadith and Tafsir packs, download manager, search, grade badges | counts verified; search under 50 ms | |
| 4 | MCP server and public docs | works from Claude Desktop and from Feeef Cloud | |
| 5 | AI chat grounded in the packs, with citations | zero fabricated references; refuses to issue rulings | |
| 6 | Mosques from OSM country packs, nearest and bearing, then offline map | Algeria pack under 3 MB, query under 5 ms | |
| 7 | Polish: mushaf pages, word by word, tajweed, widgets, opt-in sync, community corrections | by demand | |

## Known gaps in what is built

- **App.** Screens are verified by widget tests and rendered screenshots (`docs/screenshots`), not yet on a
  physical phone. That includes the two things that need hardware: reminders (permission prompt, real firing:
  [notifications.md](notifications.md)) and the compass sensor ([compass.md](compass.md)). Cold start is measured
  only on a Mac ([performance.md](performance.md)). The Feeef sign-in needs a registered OAuth client and a
  browser/redirect handler per platform. Arabic city names exist for about 42% of the bundled places; the rest
  fall back to English.
- **The Hijri date is a rule, not an announcement** ([hijri.md](hijri.md)): it can differ by a day from a
  country's announcement, and the person can shift it by up to two days. No sighted-calendar data yet.

- **Algerian method parameters.** Fajr 18 and Isha 17 are corroborated by one aggregator; the ministry's fixed
  minute adjustments are not sourced. Labeled as unverified; do not present as official.
- **Moonsighting Committee method** is not supported (it needs a lookup table we have not licensed).
- **Raw Tanzil text in CI.** The Tanzil download needs a person to accept its terms, so the end-to-end pack
  job runs only where a maintainer supplied the file.
- **No scholar reviewer yet** ([GOVERNANCE.md](../GOVERNANCE.md)); user-facing religious features stay marked
  "preview" until there is one.
