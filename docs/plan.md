# Master plan (from 2026-12-03)

The app today: Arabic Hafs text, prayer times, qibla, search, menu bar. Everything below is what is missing.
Progress is counted by `python3 scripts/plan_progress.py` (checked items / all items). An item is checked only
when it works and is tested; "blocked" items wait on a licence or a decision and are listed in
[data-licenses.md](data-licenses.md).

## Where the missing features stood

| You asked about | Status before this plan |
|---|---|
| Tafsir | Sources licensed and registered (Muyassar, Quranpedia Tabari, Ibn Kathir, Baghawi, Jalalayn); no pack, no screen. Roadmap phase 3, never started |
| Translations (fr, en) | Sources selected (QuranEnc); the base pack is Arabic only |
| Riwayat (Warsh...) and qira'at | No usable licence: Quranpedia's Warsh may be KFGQPC text underneath, KFGQPC unclear. Needs a source decision (workstream C) |
| Audio, reciters | No source with terms (EveryAyah, mp3quran unclear). Plan: stream/download from upstream, never redistribute |
| Hadith | Open-Hadith-Data selected (Arabic, ungraded); nothing built |
| Duas, adhkar, books | Not in the original roadmap and no source registered |
| AI | Roadmap phase 5. The MCP server exists; the in-app chat does not |
| Desktop | Same phone layout in a wide window, default title bar; Windows runner just added |

## A. Desktop shell (macOS + Windows)
- [x] A1 Adaptive layout helper: compact / medium / expanded by window width
- [x] A2 Sidebar navigation on wide windows instead of the floating tab bar
- [x] A3 Reader: surah list beside the text on wide windows, readable text column
- [x] A4 Today, Qibla, Settings laid out for wide windows (no stretched phone screens)
- [ ] A5 macOS window: full-size content, transparent title bar, inset traffic lights, minimum size, remembered frame (written and builds; needs a look at the real window)
- [ ] A6 Windows window: custom title bar with caption buttons, minimum size, dark title bar (written; needs a Windows build)
- [x] A7 Keyboard: Cmd/Ctrl+F search, arrows between ayat/pages, Esc back
- [x] A8 Screenshots at three window sizes checked, widget tests for the breakpoints

## B. Translations and tafsir
- [x] B1 Packer: translation kind; fr Hamidullah and en Saheeh from QuranEnc, pinned, notice kept
- [x] B2a Tafsir kind; Muyassar bundled
- [ ] B2b Classical tafsirs (Tabari, Ibn Kathir, Baghawi, Jalalayn) from the Quranpedia dump as downloadable packs. BLOCKED: author ids unverified, Quranpedia pulled 34 tafsir books on 2026-11-30 for copyright; questions in docs/data-licenses.md (item 5) must be answered by Quranpedia first
- [x] B3 Pack reader and bridge: translation and tafsir by ayah, tafsir search
- [x] B4 Optional signed packs: download, verify, install, remove (reuses atomic install)
- [x] B5 Reader UI: translation under each ayah, edition picker, tafsir sheet per ayah
- [x] B6 Attribution: QuranEnc seven terms and Quranpedia credit in About and each pack
- [x] B7 MCP tools for translation and tafsir
- [x] B8 Tests: counts per edition verified, search under 50 ms

## C. Riwayat and qira'at (blocked on a source)
- [ ] C1 Find redistributable Warsh, Qalun, Duri text; draft the permission requests
- [ ] C2 Register the chosen source in sources.json with a verdict
- [ ] C3 Pack schema: riwaya as a dimension (verse numbering differs: Warsh counts differ from Hafs)
- [ ] C4 Packer and the Warsh pack
- [ ] C5 Reader: riwaya switcher with the right script and font
- [ ] C6 Qira'at differences (farsh al-huruf) data and UI

## D. Audio
- [ ] D1 Decision record: upstream stream/download, no redistribution, reciter credit
- [ ] D2 Reciter catalog (including Warsh reciters) with each source's terms
- [ ] D3 Audio engine on macOS, Windows, Android, iOS; background and media controls
- [ ] D4 Player: mini player, ayah-by-ayah highlight, repeat, speed
- [ ] D5 Download manager per surah, storage screen
- [ ] D6 Verified by real playback on macOS and Android

## E. Hadith
- [ ] E1 Packer: hadith kind from Open-Hadith-Data (Bukhari, Muslim, Nawawi 40, Riyad as-Salihin)
- [ ] E2 Pack reader, bridge, search
- [ ] E3 UI: browse by book and chapter, search, "ungraded" label
- [ ] E4 ODbL notice and attribution
- [ ] E5 Grades: wait for Sunnah.com permission (blocked)

## F. Duas, adhkar, books
- [ ] F1 Source research and licences (Hisn al-Muslim and others)
- [ ] F2 Pack kind and packer
- [ ] F3 UI: morning and evening adhkar with counters, duas by occasion, reminders
- [ ] F4 Books library: source decision (likely blocked on licences)

## G. AI
- [ ] G1 Design: answers only from the packs, citations checked, no rulings
- [ ] G2 In-app retrieval layer (same tools as the MCP server)
- [ ] G3 Feeef backend endpoint to Feeef Cloud AI (backend repo; key never in the app)
- [ ] G4 Chat UI with citations that open the ayah or hadith
- [ ] G5 Evaluation set: zero fabricated references, refusal tests pass

## H. Later (roadmap phases 6 and 7)
- [ ] H1 Mosques pack from OSM and nearest list
- [ ] H2 Offline map
- [ ] H3 Mushaf pages, word by word, tajweed
