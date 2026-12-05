# Mushaf pages, tajweed, word by word (plan H3)

## Mushaf pages (done)
`MushafScreen` (Quran tab, "Mushaf pages"): the 604 Madinah pages, swipe right or use the buttons to turn, header with page and juz, a surah name card where a surah starts, the basmala, ayah rings that open the ayah sheet. Opens at the page of the last reading position. Text comes from the base pack (`quran.page`), page boundaries from Tanzil metadata. Test: every ayah is on exactly one page, in order (6,236 over 604 pages).

**Not the printed layout.** The lines break where the screen does, not where the printed mushaf does. A line-exact mushaf needs KFGQPC's page fonts or per-line word data; both are `unclear` in data-licenses.md (KFGQPC terms, Quran Foundation QCF fonts). Nothing ships until a source with terms exists.

## Tajweed colours (done)
- **Source**: cpfair/quran-tajweed, CC BY 4.0 (data), 60,057 annotations in 18 rules. Registered as `tajweed-cpfair` in `data/sources.json` (sha256 pinned).
- **Problem found and fixed**: the offsets index the April 2017 Tanzil text; our text is v1.1 (2021), where 309 ayat were re-spelled, and our base pack strips the basmala Tanzil puts in front of each surah's first ayah. `data/scripts/build_tajweed.py` moves every annotation through a character alignment of the two texts and subtracts the basmala. 1,745 offsets moved, none dropped. Marks fall on the same letters before and after (checked rule by rule), and a Flutter test checks every mark against the base text (all inside the ayah, qalqalah only on qalqalah letters).
- **Pack**: kind `tajweed`, `tajweed-hafs`, 18 rules, 880 KB database, 284 KB download; the pack records the sha256 of the Tanzil text its ranges were made for. `make tajweed` / `make app-pack`.
- **UI**: a colour button in the reader and page toolbars opens a sheet with the switch (off by default) and a legend. Seven families: madd, ghunnah, idghaam, ikhfa, iqlab, qalqalah, "not pronounced" (hamzat al-wasl, lam shamsiyya, silent letters). Light and dark palettes; spans keep letters joined.
- **Before release**: the repo is unmaintained and its rules are decision trees; the scholar reviewer must check the colouring. The note in the sheet says to learn the rules from a teacher.

## Word by word (blocked)
No translation source with terms: the Quranic Arabic Corpus word glosses are non-commercial and the English glosses have unclear upstream rights; Quran.com's word data has no stated redistribution licence. Splitting the Arabic into tappable words without meanings was not built (little value alone). Revisit if a source is cleared.
