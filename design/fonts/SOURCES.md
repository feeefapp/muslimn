# Font sources

Every font here comes from its upstream release. Nothing is taken from a mirror, a CDN or a font site.
`scripts/build_fonts.py` re-downloads the archives into a fresh temporary directory, refuses to continue
unless every sha256 below matches, reads only the named members, and subsets them into `dist/`.
The pins live in machine-readable form in [`sources.json`](sources.json). Retrieved 2026-12-02.

## Amiri Quran (Quran text)

| | |
|---|---|
| Version | 1.003 (released 2025-06-13) |
| Source | https://github.com/aliftype/amiri/releases/download/1.003/Amiri-1.003.zip |
| Archive sha256 | `81af0aff7d2086d8af24cea7202f7546130997982534691373485cd96744d05e` (1,033,533 bytes) |
| Member used | `Amiri-1.003/AmiriQuran.ttf`, sha256 `e2a47644762d16bdfb6d33e0d8db8c6ff30beae84150ef5a705316bbd829455c` |
| License | SIL OFL 1.1, `Amiri-1.003/OFL.txt` sha256 `72de68e5954f4fdd24702292ef5a32f003ca960ec9330dc86e5eefb5dffb9b22`, kept as [`amiri-quran/OFL.txt`](amiri-quran/OFL.txt) |
| Copyright | 2010-2022 The Amiri Project Authors (https://github.com/aliftype/amiri) |
| Reserved Font Name | none declared (the license header has no "with Reserved Font Name" clause), so the subset keeps the name "Amiri Quran" |
| Same file as | Google Fonts `ofl/amiriquran/AmiriQuran-Regular.ttf` (identical size, 136,920 bytes); upstream is aliftype/amiri, there is no separate Amiri Quran repository |

Subset: all code points and all layout features kept (`--unicodes=* --layout-features=*`); only hinting and the
`meta`/`DSIG` tables are dropped. Shaping of Al-Fatiha, Al-Baqarah 2:1-5, waqf signs and ayah-end markers was
compared glyph by glyph against the upstream file with HarfBuzz and is identical. Result: 1,433 of 1,446 glyphs
(the rest are unreachable from any code point or feature).

Why this one: it is built for Quran text, carries the full Uthmani mark repertoire (tajweed marks, small alef,
dagger alef, waqf signs U+06D6-U+06DC, ayah-end enclosing digits, rub el hizb and sajda signs; see the specimen)
and has a clear OFL license. No alternative was needed.

## IBM Plex Sans Arabic (basis of Deen Sans, the UI face)

| | |
|---|---|
| Version | release `@ibm/plex-sans-arabic@1.1.0` (2024-11-13); the font files report Version 1.005 |
| Source | https://github.com/IBM/plex/releases/download/%40ibm%2Fplex-sans-arabic%401.1.0/ibm-plex-sans-arabic.zip |
| Archive sha256 | `f03915581aea37d82792c188b08064023a73494d679b8e19f85f5971db714013` (3,898,251 bytes) |
| Members used | `ibm-plex-sans-arabic/fonts/complete/ttf/IBMPlexSansArabic-ExtraLight.ttf` sha256 `9aa2b0e05f0a19ddf7ea6b05ca20ec040c06d94c27108ff1913b528575724e00` |
| | `.../IBMPlexSansArabic-Light.ttf` sha256 `33290a15a3563330dd41168b7b14ab8e45f961ccbe20a5c83d0a0c94d1cd4b6c` |
| | `.../IBMPlexSansArabic-Medium.ttf` sha256 `eef162792cf2a6ba5af7943af9f86843b1286ab67aaf615c18c07fd8e97a4a90` |
| License | SIL OFL 1.1, `ibm-plex-sans-arabic/LICENSE.txt` sha256 `7e6b2818edbd8f6a01ae80641cc8f16a51080d08fb4e532be3a0b6f74adb07da`, kept as [`deen-sans/OFL.txt`](deen-sans/OFL.txt) |
| Copyright | 2017 IBM Corp. |
| Reserved Font Name | "Plex" |

The Reserved Font Name applies, so every subset is renamed (OFL 1.1, section 3): family **Deen Sans**, styles
ExtraLight 200, Light 300, Medium 500, PostScript names `DeenSans-ExtraLight` and so on. The copyright and
license records of the upstream files are preserved in the name table and in `deen-sans/OFL.txt`; the word
"Plex" appears only in those preserved notices, never in a font name.

Subset (`fonts/subsets/deen-sans.unicodes.txt`): Basic Latin, Latin-1 (all French accents and guillemets),
oe ligatures, typographic punctuation, euro, Arabic letters, harakat, Quranic honorific signs U+0610-U+061A,
Arabic-Indic and extended digits, a handful of Persian/Urdu/Maghrebi letters, ornate parentheses and the
presentation forms for Allah, salla and jalla jalaluhu, plus Presentation Forms-B. Layout features kept:
`ccmp locl calt liga rlig init medi fina isol rtlm kern mark mkmk curs`. Hinting and unused tables dropped.
Two empty glyphs are added for U+202F (narrow no-break space) and U+2009 (thin space), 200 units wide, which
French typography needs and the upstream face lacks. Shaping of Arabic, French and mixed samples is identical
to the upstream files (HarfBuzz comparison).

## Built files

| File | TTF (Flutter) | WOFF2 (web) |
|---|---:|---:|
| `AmiriQuran-Regular` | 136,420 | 62,656 |
| `DeenSans-ExtraLight` | 78,768 | 30,416 |
| `DeenSans-Light` | 78,776 | 30,332 |
| `DeenSans-Medium` | 80,296 | 30,264 |
| **Set** | **374,260** | **153,668** |

Budget: whole set under 400 KB. Met by both formats; an app or a page ships one format, never both.

## Considered and not used

- **Readex Pro 1.205** (variable, OFL, https://github.com/google/fonts/tree/main/ofl/readexpro): its "200" and "300"
  render noticeably heavier than Plex ExtraLight and Light, it has no glyph for the salla/Allah ligatures
  U+FDFA/U+FDF2, no Quranic marks, no dotted circle, and proportional Latin digits. Rejected after a side-by-side
  render (see `../README.md`).
- **KFGQPC Uthmanic Script HAFS**: not evaluated; as far as I know it ships under its publisher's own terms rather than the OFL, which is not re-checked here.
