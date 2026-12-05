# Adhkar and duas (workstream F)

36 items in 9 sections (morning and evening, after the prayer, sleep and waking, home, food, toilet and wudu, travel,
distress, duas from the Quran). Counts and the section choice are ours. **No Arabic is typed by hand** except five
one-phrase dhikr (subhan Allah, alhamdulillah, Allahu akbar, bismillah) which the source narrates in the verb form
("sabbaha") rather than as a phrase: those are flagged `literal` and kept to the plain phrase.

- Quran items (`quran: [surah, from, to]`) carry only the reference; the app reads the words from the base pack.
- Hadith items carry the supplication cut from the cited hadith of the pack (vowel marks kept) and `source: {pack, number}`;
  the app shows the book and number and opens the hadith.
- `python3 data/scripts/build_adhkar.py` rebuilds `data/adhkar/adhkar.json` from `data/raw/hadith-open-hadith-data-ar`
  and fails if an anchor no longer matches. `make adhkar` signs it into `out/adhkar/adhkar` (dev key); `make app-pack`
  bundles it.
- A Flutter test (`level16_test.dart`) checks every non-literal excerpt occurs, normalized, in the hadith it cites.

**Before a release** the scholar reviewer checks which supplications are included, their counts and the instruction notes.
Sources that were considered and rejected are in [data-licenses.md](data-licenses.md).

## Reminders (F3b)
Two optional reminders on the Reminders screen: **morning adhkar** 15 minutes after Fajr and **evening adhkar** 15 minutes after Asr (`AdhkarKind`, `adhkarDelay` in `app/lib/src/notify/reminder.dart`). They are `Reminder`s with `adhkar` set, use ids slots 6 and 7 of the day, share the 60-notification window with the prayers (the window shrinks as more are on) and ignore the prayer lead. Off by default; the master "Prayer reminders" switch (and its permission request) governs them too. The notification only says it is time and to open Muslimn; tapping does not deep-link yet. Tests: `app/test/reminders_test.dart`, `app/test/screenshots/level22_test.dart`.
