# Hadith (workstream E)

Source: Open-Hadith-Data (mhashim6), pinned at commit `1515f6cba21efed20d8916bf55acef1dffa0d2d5`, ODbL 1.0 + DbCL 1.0 (see
[data-licenses.md](data-licenses.md)). Arabic text only, **every hadith ungraded**.

## Build

```bash
git clone https://github.com/mhashim6/Open-Hadith-Data data/raw/hadith-open-hadith-data-ar/repo
git -C data/raw/hadith-open-hadith-data-ar/repo checkout 1515f6cba21efed20d8916bf55acef1dffa0d2d5
make hadith        # nine packs in out/hadith/ (dev key); `make app-pack` also bundles eight into the app
```

`muslimn-packer build-hadith <Folder> --pack-id hadith-bukhari --out DIR` reads the `*_mushakkala*` CSV (the text
with vowel marks), checks the file's sha256 and row count against `integrity.csv` in `data/sources.json`, checks the
numbers run 1..n with no gap, drops the invisible U+200F/U+200E marks upstream wraps around highlighted words, and
collapses whitespace. Words and vowel marks are untouched. The third CSV column in some files is commentary from another
work: it is not read.

## Pack format

`kind: hadith`, one pack per collection. Table `hadith(number, text, text_norm)` plus an FTS5 index over `text_norm`
(vowel marks and alef forms folded, like the Quran search). Numbers are the source's own ordinal (Bukhari has 7008, not
the 7563 of other numberings). Cross-source joins would need a mapping first.

## What ships

| Pack | Hadith | Bundled |
|---|---|---|
| hadith-bukhari / muslim / abudawud / tirmidhi / nasai / ibnmajah / malik / darimi | 7008 / 5362 / 4590 / 3891 / 5662 / 4332 / 1594 / 3367 | yes (about 12.6 MB compressed) |
| hadith-ahmad | 26363 | no: 52 MB installed. Built by `make hadith`; the app lists it once installed |

Not in the source, so not shipped: Riyad as-Salihin, Nawawi 40, grades, translations. E5 (grades) waits on Sunnah.com.

## App

Library tab: one row per collection. A book screen lists 40 at a time with search over the whole book. A hadith opens in
full with the ungraded notice, the credit line, copy with reference and previous/next. About lists the credit.
