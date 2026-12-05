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
- [x] D1 Decision record: upstream stream/download, no redistribution, reciter credit
- [x] D2 Reciter catalog (including Warsh reciters) with each source's terms
- [ ] D3 Audio engine on macOS, Windows, Android, iOS; background and media controls
- [x] D4 Player: mini player, ayah-by-ayah highlight, repeat, speed
- [x] D5 Download manager per surah, storage screen
- [ ] D6 Verified by real playback on macOS and Android

## E. Hadith
- [x] E1 Packer: hadith kind from Open-Hadith-Data (nine collections; Nawawi 40 and Riyad as-Salihin are not in the source, see docs/hadith.md)
- [x] E2 Pack reader, bridge, search
- [x] E3 UI: Library tab, browse by book (the source has no chapters), search, "ungraded" label
- [x] E4 ODbL notice and attribution (pack meta, detail page, About)
- [ ] E5 Grades: wait for Sunnah.com permission (blocked)

## F. Duas, adhkar, books
- [x] F1 Source research and licences: every Hisn al-Muslim dataset found is unlicensed or scraped, so the set is our own curation over the cleared Quran and hadith texts (data-licenses.md)
- [x] F2 Pack kind and packer (`adhkar` kind, `muslimn-packer build-adhkar`, `data/scripts/build_adhkar.py`, 36 items in 9 sections)
- [x] F3 UI: adhkar sections with tap counters and haptics, source line that opens the hadith (Library tab)
- [x] F3b Adhkar reminders: morning 15 min after Fajr, evening 15 min after Asr, own switches on the Reminders screen, share the 60-notification window (docs/adhkar.md)
- [x] F4 Books library: source decision made: blocked, nothing ships until a source with terms exists (data-licenses.md)

## G. AI
- [x] G1 Design: answers only from the packs, citations checked, no rulings (docs/ai.md)
- [x] G2 In-app retrieval layer (Quran, translations, tafsir, hadith; `AskService`)
- [x] G3 Feeef backend endpoint to Feeef Cloud AI: own `muslimn` Cloud project with a $1000 grant, key only in backend env, daily caps (docs/ai.md)
- [x] G4a "Ask the sources" screen: cited passages that open the ayah or hadith, ruling notice
- [x] G4b Opt-in "Summarise with AI" in that screen, shown only after the citation check (the Feeef sign-in must be wired for release builds, see docs/ai.md)
- [x] G5a Deterministic checks: citation checker and ruling guard tested (made-up, not-retrieved, missing citations, ruling words in ar/fr/en)
- [x] G5b Live evaluation with a real model: 17 questions, zero fabricated references, refusal and injection cases (docs/ai-eval.md)

## H. Later (roadmap phases 6 and 7)
- [x] H1 Mosques pack from OSM and nearest list (7,995 mosques, 311 KB, offline nearest list from the chosen city; docs/mosques.md)
- [x] H2 Offline map (own Mercator painter over a 5.4 MB OSM pack: main roads, coast, places, mosques; docs/map.md)
- [x] H3a Mushaf pages: 604 swipeable pages (flowing text, not the printed line layout; docs/mushaf.md)
- [x] H3b Tajweed colours from cpfair/quran-tajweed (CC BY 4.0), mapped onto our text, pack + legend + toggle
- [ ] H3c Word by word. BLOCKED: no word-gloss source with terms (Quranic Arabic Corpus is non-commercial)
- [ ] H3d Printed-mushaf line layout. BLOCKED: needs KFGQPC or QCF page fonts/line data, terms unclear
