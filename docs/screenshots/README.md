# Screenshots

Rendered by the app's own widget tests from the real code, the real Rust bridge and the real base pack
(`app/test/screenshots/level*_test.dart`). They are **not** captured from a device, except `16` (macOS) and `20` (Android). The clock is pinned to
15:20 in Algiers on 2 December 2026, so prayer times are the same on every run.

The app is named **مسلمٌ** (the repository and package id stay `muslimn`). Levels `01`–`19` were first rendered with the
earlier green look and are re-rendered with the blue one; `20` (Android captures): Today and the launcher icon are re-captured with the new look; the exact-alarm notice and the fired notification still show the old icon and name.

Regenerate: `make app-test` (or `cd app && flutter test`), then `python3 docs/screenshots/tools/make_sheets.py` for the contact sheets.

| Files | Level |
|---|---|
| `01`–`04` | First launch: welcome, place, optional Feeef account, ready |
| `05`–`07` | Quran: surah and juz lists, reader (flow and by verse), ayah sheet |
| `08` | Search over the real text, with highlighted matches |
| `09`–`11` | Prayer times, qibla (no sensor, turning, aligned), prayer settings |
| `12`–`14` | Settings, language sheet, About with the data credits |
| `15` | A wide window |
| `16` | The real macOS app (debug build, Impeller glass) captured from its own window, not rendered by a test |
| `17` | Prayer reminders: off, on with a lead, permission refused, the settings row |
| `18` | The Hijri date on Today (Arabic, French) and its shift in prayer settings |
| `19` | The first-launch splash, shown while the core opens and the Quran pack installs |
| `20` | **Real Android captures** (emulator, API 34, debug build; `adb` screencap): Today, the exact-alarm notice on Reminders, the launcher icon in the app drawer, and a reminder that fired on the minute |
| `21` | The مسلمٌ look: blue palette, the Today sky photo for each phase of the day (dawn, day, golden hour, dusk, night) in en/fr/ar and light/dark, and the blue wash behind Quran and Settings |
| `22` | The macOS menu bar panel ([menu-bar.md](../menu-bar.md)): `22-real-macos-menubar-*` are the real panel with its arrow, captured from its window (debug build); `22-menubar-*` are rendered by the widget tests (English light, English light with the arrow at the right edge, Arabic dark, French at dawn, no place yet) |
| `sheets/` | Contact sheets per level |
