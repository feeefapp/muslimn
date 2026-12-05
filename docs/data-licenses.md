# Data licenses (Phase 0)

Facts checked against each source's own terms on **2026-12-02**. Full record, evidence URLs and conditions: `data/sources.json` (48 datasets, validated against `data/sources.schema.json` and by `muslimn-packer check-sources`). The packer refuses any dataset that is not `ok` or `ok-with-conditions`.

## Verdicts

| Slot | Dataset | Verdict | Key condition |
|---|---|---|---|
| Quran text (Hafs) | Tanzil Uthmani v1.1 (**selected**) | ok-with-conditions | CC BY 3.0, verbatim only; copyright block kept in every derived file; search normaliser in a separate index |
| Quran metadata | Tanzil `quran-data.xml` (**selected**) | ok-with-conditions | Header says `cc-by`, no version; credit Tanzil, keep header |
| Quran text (Warsh/Qalun) | Quranpedia mushafs | unclear | Dump licence is explicit, but its Hafs files may be KFGQPC text underneath |
| Quran text / font | KFGQPC | unclear | No readable licence on the redesigned site; do not bundle |
| Quran text | Quran Foundation API | blocked | No redistribution, 1-week cache limit |
| Audio | EveryAyah, mp3quran, KFGQPC sounds, Islamic Network CDN | unclear | No terms (first two), or user-download only (CDN); reciters keep their rights |
| Audio | Quran Foundation | blocked | Quran Foundation terms: no redistribution, 1-week cache limit |
| French translation | QuranEnc Hamidullah (**selected**) | ok-with-conditions | Seven QuranEnc terms: no modification, credit publisher and QuranEnc, state version, keep metadata, send notes, update to latest |
| English translation | QuranEnc `english_saheeh` (**selected**, Noor International edition) | ok-with-conditions | Same seven terms |
| Other translations | QuranEnc Rashid, Montada, Rwwad, Hilali-Khan | ok-with-conditions (candidates) | Same seven terms |
| Translations | Tanzil (fr Hamidullah, en Sahih, Pickthall, Yusuf Ali, Amazigh Mensur) | unclear | "Non-commercial only", permission from translator; an open-source app can be forked commercially |
| Hadith (Arabic, ungraded) | Open-Hadith-Data (**selected**) | ok-with-conditions | ODbL 1.0 + DbCL: the hadith pack is a Derivative Database, offered under ODbL; no grades, no translations |
| Hadith | Sunnah.com | blocked | No mass reproduction of whole collections; offline dump "not available yet" |
| Hadith | fawazahmed0 API, HadeethEnc | unclear | Unlicense on the repo but sources undocumented; HadeethEnc states no terms |
| Hadith | AhmedBaset JSON, meeAtif (HF), freococo, quranlab | rejected | Scraped from Sunnah.com or NC-SA or mixed per row |
| Tafsir | Quranpedia classical: Tabari, Ibn Kathir, Baghawi, Jalalayn (**selected**) | ok-with-conditions | Credit Quranpedia + dump version, keep current, strip GPL/MIT morphology fields; author ids not yet verified |
| Adhkar and duas | Our own curation over the Quran (Tanzil) and Open-Hadith-Data (**selected**) | ok-with-conditions | Selection, order, counts and titles are ours; every Arabic text is the Quran's or cut from a hadith of the ODbL pack (the pack carries both credits and stays ODbL). Built by `data/scripts/build_adhkar.py`; the scholar reviewer must check the choice and counts before release |
| Adhkar (Hisn al-Muslim datasets) | YousefAsalya/Islamic-Pro-azkar-API (MIT label), rn0x/Adhkar-json, osamayy/azkar-db | rejected | The MIT label is a repackager's: the data was scraped from hisnmuslim.com (read in its `fetch_ar.py`), the English translator is unnamed and the Turkish is Google Translate. rn0x and osamayy have no licence at all. al-Qahtani's book is not cleared by any of them |
| Books library | any | blocked | No source with terms found; not shipped (see plan F4) |
| Tafsir | QuranEnc Muyassar (**selected**), Mukhtasar ar/fr | ok-with-conditions | Same seven QuranEnc terms |
| Tafsir | Sa'di (Arabic), spa5k API | unclear | No Arabic Sa'di source with terms; spa5k mixes Quran Foundation content |
| Tafsir | Quran Foundation API | blocked | Redistribution forbidden |
| Mosques | OSM via Geofabrik Algeria (**selected**) | ok-with-conditions | ODbL: attribution plus share-alike on the mosque pack; non-OSM data in separate tables |
| Mosques | Public Overpass | rejected | Small queries only, not a bulk source |
| Tajweed | cpfair/quran-tajweed (**selected**) | ok-with-conditions | CC BY 4.0 data on the Tanzil text; credit in About and pack; offsets mapped onto our text by `data/scripts/build_tajweed.py`; scholar reviewer must check the colouring |
| Word by word | Quranic Arabic Corpus; Quran.com word data | blocked | QAC is non-commercial with unclear gloss origins; Quran.com data has no stated redistribution licence |
| Mushaf page layout | KFGQPC page fonts; Quran Foundation QCF fonts | unclear | Printed-mushaf lines need one of them; not shipped |
| Basemap | Protomaps PMTiles (not used for now, see docs/map.md; the offline map is our own cut of the OSM extract, ODbL, credit shown on the map and in About) | ok-with-conditions | Produced Work of OSM: visible "© OpenStreetMap" on the map; do not call a modified fork "Protomaps" |
| Geomagnetic | NOAA/BGS WMM2025 (**selected**) | ok | Public domain; expires 2029-12-31 |
| Prayer method | Algerian Ministry (**selected**) | ok-with-conditions | Numeric parameters only; angles (Fajr 18, Isha 17) corroborated only by AlAdhan, adjustments not yet sourced |
| Prayer method | AlAdhan method list | unclear | No terms: cross-check only, never shipped |
| Places (city picker) | GeoNames `cities15000`, `alternateNamesV2`, `countryInfo` (**selected**) | ok-with-conditions | CC BY 4.0: credit GeoNames in About; rebuilt by `data/scripts/build_places.py` into `app/assets/places.json` |
| Places (Arabic names) | Wikidata labels, matched by GeoNames id (**selected**) | ok | CC0: no condition. Fetched by `data/scripts/fetch_wikidata_ar.py`, used only where GeoNames has no Arabic name; credited in About as a courtesy |

Nothing in the **selected** set covers: audio, graded hadith, French hadith, an Arabic Sa'di, Warsh text.

## Needs a human decision

1. **Sunnah.com (Hadith Foundation).** May Muslimn ship an offline pack of the Arabic text, English text and grades of Bukhari and Muslim (and Riyad as-Salihin, Nawawi 40) under an open licence, with attribution? Section 8 of their About page forbids mass reproduction; their Developers page says an offline dump "is not available yet".
2. **EveryAyah owner (contact page at https://quran.zendesk.com/hc/en-us) and the reciters.** May we host or pack your ayah-level audio, and under what credit? Alternative that needs no permission: the app downloads from upstream straight to the user's device and we only link.
3. **King Fahd Complex (KFGQPC, info@qurancomplex.gov.sa).** (a) May the Uthmani Hafs Unicode text and its fonts be bundled in a free open-source app? (b) What are the terms for the recordings formerly listed at `/sounds/`? Meanwhile the app renders Tanzil text with an OFL font (below).
4. **Tanzil Project.** (a) Is a SQLite pack of the text, with the notice in a meta table and the full text unchanged, a "verbatim" copy? (b) Which CC BY version covers `quran-data.xml`? (c) Do you hold permission from Ramdane At Mansour (Amazigh), Saheeh International, and the Pickthall and Yusuf Ali editions that covers a free app?
5. **Quranpedia (quranpedia.net).** (a) Which authors do book ids 4, 2, 136 and 272 map to? (b) Are the Hafs, Warsh and Qalun mushaf files KFGQPC text, and if so did you get the Complex's permission? (c) Do you have an Arabic Sa'di? (d) Which rights caused the 34 books removed on 2026-11-30, and can we be told of future removals?
6. **QuranEnc / IslamHouse.** (a) Does a downloadable Muslimn pack on our own CDN count as "re-publish" under your seven terms, and how often should the app check for updates? (b) Is the hadeethenc.com API under the same terms? (c) Is there an Arabic Sa'di edition we may use?
7. **fawazahmed0 (hadith-api).** Where do the Arabic and French texts and the grades come from, and under what licence were they given to you?
8. **Algerian Ministry of Religious Affairs and Wakfs (marw.gov.dz).** What are the official angles and fixed minute adjustments, per city or national? (The 1448 AH PDFs for Alger, Djelfa and Adrar were not read in Phase 0.)
9. **Owner (decision, not a permission).** Accept that Phase 3 ships Arabic hadith as "ungraded" from Open-Hadith-Data, or wait for a graded source. Accept ODbL for the hadith and mosque packs.

## Obligations the app must show

Show these in the About / Data licences screen and in each pack manifest (exact lines are in `data/sources.json`, `license.attribution`).

- **Tanzil text.** "Tanzil Quran Text (Uthmani), Version 1.1. Copyright (C) 2007-2026 Tanzil Project. License: Creative Commons Attribution 3.0. Source: https://tanzil.net". Keep the file's copyright block unchanged in the pack (meta table) and in any file containing a substantial part of the text.
- **Tanzil metadata.** "Tanzil Quran metadata (quran-data.xml), (C) 2008-2009 Tanzil.info, license CC BY. Source: https://tanzil.net/docs/quran_metadata".
- **QuranEnc editions** (translations, Muyassar). "<edition>, <publisher>. Source: QuranEnc.com (https://quranenc.com), edition <key>, version <n>". Publisher named as on the edition page, version stated, notes route to QuranEnc, latest version fetched.
- **Quranpedia tafsir.** "الموسوعة القرآنية quranpedia.net (https://quranpedia.net), dump version <date>". Keep current via `/api/v1/changes`.
- **Open-Hadith-Data.** "Hadith Arabic text: Open-Hadith-Data project (mhashim6), from Islam Ware via hadith-islamware. Open Database License 1.0, Database Contents License 1.0." (Our wording.) Pack offered under ODbL.
- **OpenStreetMap (mosques and basemap).** "© OpenStreetMap contributors (ODbL 1.0), https://www.openstreetmap.org/copyright"; the map shows "© OpenStreetMap" in its corner.
- **GeoNames (places).** "City names and coordinates: GeoNames (https://www.geonames.org), Creative Commons Attribution 4.0; some Arabic names from Wikidata (CC0)." Shown in About; the file records its own source line.
- **WMM.** "World Magnetic Model WMM2025, NOAA NCEI and British Geological Survey (produced by NGA and DGC); US Government work, public domain." (Our wording, not required.)
- **Ministry method.** "Prayer-time parameters follow the Algerian Ministry of Religious Affairs and Wakfs (marw.gov.dz)." (Our wording; times are computed, not the published tables.)
- **Quran Foundation.** Only if QF fonts or Mushaf images are used later: their credit. No QF content is used today.
- **Font.** Amiri is OFL 1.1: keep its licence file. It is the rendering fallback; the KFGQPC font is not cleared.
- **Background photos (Today).** Five photographs from unsplash.com, bundled in `app/assets/backgrounds/` as cropped WebP files (nothing is fetched at run time). The [Unsplash License](https://unsplash.com/license) allows free use, with or without credit, but not selling the photos as they are or building a competing photo library. Credit is given anyway, in About and in the table below. Only `images.unsplash.com` free photos are used, never Unsplash+.

| File (phase of the day) | Photo id | Photographer | Subject |
|---|---|---|---|
| `dawn.webp` | `photo-1761939997620-57aefb9dd808` | Alim (@apyfz) | Mosque minaret lit against a twilight sky |
| `day.webp` | `photo-1591390118055-2e85b079877f` | Elina Sitnikova (@elpan_19) | White and green building under clouds |
| `golden.webp` | `photo-1620583946569-9a40b459ab2c` | Asfand Yar (@asfand_0) | Tower in silhouette at sunset |
| `dusk.webp` | `photo-1618671308741-24dedf9253a4` | Esmonde Yong (@esmonde) | White dome by the water at sunset |
| `night.webp` | `photo-1531804308561-b6438d25a810` | Nouman Younas (@noumanyounas) | Badshahi Mosque minaret, Lahore |

  Each file is the original cropped and resized to 1080 x 1400 and saved as WebP.

## Packer notes

- Tanzil text: the basmala is prefixed to the first ayah of every surah except 1 and 9 in the Uthmani file; the packer must split it.
- Hadith numbering: Sunnah.com Muslim numbers (3033-based, letter suffixes) differ from fawazahmed0's (ending at 7563); a mapping is needed before any cross-source join.
- Counts: 114 surahs, 6236 ayat (QuranEnc and EveryAyah agree); WMM2025 test values in `conformance/wmm2025-test-values.txt`.
