# Screenshots

Rendered by the app's own widget tests from the real code, the real Rust bridge and the real base pack
(`app/test/screenshots/level*_test.dart`). They are **not** captured from a device. The clock is pinned to
15:20 in Algiers on 2 December 2026, so prayer times are the same on every run.

Regenerate: `make app-test` (or `cd app && flutter test`).

| Files | Level |
|---|---|
| `01`–`04` | First launch: welcome, place, optional Feeef account, ready |
| `05`–`07` | Quran: surah and juz lists, reader (flow and by verse), ayah sheet |
| `08` | Search over the real text, with highlighted matches |
| `09`–`11` | Prayer times, qibla (no sensor, turning, aligned), prayer settings |
| `12`–`14` | Settings, language sheet, About with the data credits |
| `15` | A wide window |
| `16` | The real macOS app (debug build, Impeller glass) captured from its own window, not rendered by a test |
| `sheets/` | Contact sheets per level |
