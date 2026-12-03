# Muslimn design foundation

Fonts and icons for Muslimn. The layout comes from the Feeef UI kit; the two things that are Muslimn's own are the
**hairline icon set** and the **thin type**. Arabic (right to left) is the primary script, then French and English.

Open [`specimen.html`](specimen.html) (it needs no server and fetches nothing: the icon grid and tokens are embedded) to see everything rendered: all icons at
16/24/32, the type scale in Arabic, French and English, Al-Fatiha in the Quran face, light and dark, RTL and LTR.

## Principles

1. **Hairline stroke.** One stroke for every icon: 8 units on a 256 grid (1/32 of the icon box, round caps and
   joins). That is 0.5px at 16, 0.625px at 20, 0.75px at 24, 1px at 32. Measured from Phosphor's `thin` sources
   (`stroke-width="8"` on the 256 viewBox); my outliner reproduces their official outlines to within 0.5% of area.
   It rejects any custom stroke that is not 8, so custom icons cannot drift.
2. **One grid.** Every glyph lives on the same 256 x 256 box (1em in the font, 1024 units per em). Circles sit at 28-228
   and nothing goes outside 12-244.
3. **One weight per role.** Deen Sans ships three weights only: 200 display (24px and up), 300 reading text, 500
   labels and emphasis. No bold, no synthetic bold. Active states use colour, not a heavier stroke or weight.
4. **Tiny.** Icon font 18 KB (8 KB WOFF2), whole font set under 400 KB in either format.
5. **Arabic first.** Arabic gets its own sizes and leading (body 17/1.75 against 16/1.5), is never letter-spaced,
   and directional icons mirror by themselves in RTL.

## What is here

```
design/
  specimen.html            rendered proof, generated regions between markers
  tokens.json              type scale (ar/fr/en), icon sizes, stroke rule, spacing unit 4
  icons/
    icons.json             names, groups, rtl flags, keywords, roles (tab.today = mosque, ...)
    codepoints.json        stable codepoints, append only
    draw/                  stroke-drawn sources of the 9 custom icons
    src/                   filled glyph outlines, one per icon: what the font is built from
    dist/                  deen-icons.ttf .woff2 .json .css (generated, committed)
    LICENSE-phosphor       MIT license of the imported glyphs
  fonts/
    sources.json SOURCES.md  upstream pins (url, sha256) and notes
    subsets/               unicode ranges for the UI face
    amiri-quran/ deen-sans/  OFL.txt of each upstream
    dist/                  AmiriQuran-Regular, DeenSans-ExtraLight/Light/Medium, .ttf and .woff2
    fonts.css              @font-face for the web
  scripts/                 build-icons, outline-icons, import-phosphor, build-fonts, build-specimen, check
  THIRD_PARTY.md           every upstream: name, version, license, url, sha256
```

## Numbers

| | Count / size | Budget |
|---|---|---|
| Icons | 70 (61 Phosphor thin copied unmodified, 9 custom), 8 flagged to mirror in RTL | about 60 |
| `deen-icons.ttf` | 18,096 B | 25 KB |
| `deen-icons.woff2` | 8,084 B | 25 KB |
| Amiri Quran | 136,420 B ttf, 62,656 B woff2 | |
| Deen Sans 200 / 300 / 500 | 78,768 / 78,776 / 80,296 B ttf, 30,416 / 30,332 / 30,264 B woff2 | |
| Font set (text) | 374,260 B ttf (Flutter), 153,668 B woff2 (web) | 400 KB |

Custom icons: `qibla` (compass with a Kaaba at the needle tip), `kaaba`, `mosque` (dome and minaret; Phosphor's
mosque has no minaret, so this one is drawn), `rub-el-hizb`, `prayer-rug`, `tasbih`, `rehal` (open book on an
X stand), `sunrise`, `sunset` (Phosphor has only `sun-horizon`).

## Use it

**Web.**

```html
<link rel="stylesheet" href="design/fonts/fonts.css">
<link rel="stylesheet" href="design/icons/dist/deen-icons.css">
<i class="di di-24 di-qibla"></i>       <!-- sizes: di-16 di-20 di-24 di-32 -->
<i class="di di-arrow-left"></i>         <!-- flagged icons flip by themselves under :dir(rtl) -->
<i class="di di-play di-keep"></i>       <!-- di-keep cancels the flip, di-flip forces it -->
```

**Flutter.** Depend on the package (`muslimn_design: {path: ../design}`); it registers the fonts, so the
app declares nothing. Icons carry their package, text styles name it once.

```dart
import 'package:muslimn_design/muslimn_design.dart';
Icon(DeenIcons.qibla, size: 24);   // arrows, carets, play, skip flip in RTL (matchTextDirection)
Text('...', style: TextStyle(fontFamily: MuslimnFonts.ui, package: MuslimnFonts.package, fontWeight: FontWeight.w300, fontSize: 17, height: 1.75));
```

Take sizes and line heights from [`tokens.json`](tokens.json), not from memory. Quran text: `AmiriQuran` 400 only, line
height 2.0 to 2.3, because the face carries 1.8em of ascent and 0.63em of descent plus stacked tajweed marks.

## Fonts, and why Deen Sans

**Quran text: Amiri Quran 1.003** (OFL, no Reserved Font Name, so the name stays). It keeps every glyph and every
layout feature; shaping of Al-Fatiha, Al-Baqarah 2:1-5 with waqf signs, dagger alef, maddah, small waw and the
ayah-end enclosing digits is glyph-for-glyph identical to the upstream file. **UI face: Deen Sans = IBM Plex Sans
Arabic ExtraLight 200, Light 300 and Medium 500**, subset and renamed (its license reserves the name "Plex").
I rendered it side by side with Readex Pro at the same numeric weights (the specimen shows Deen Sans at every
size; the comparison used the upstream Readex Pro 1.205 file): Plex's 200 and 300 are genuinely hairline and still
hold up at 14-16px, where Readex's "200" and "300" came out noticeably heavier, so Plex is the one that
delivers the thin look the owner asked for; Plex's Arabic and its Latin (the Latin is Plex Sans) sit together in
mixed lines such as "Fajr 05:42 الفجر" without a visible step; its Latin digits are tabular,
which keeps prayer times and countdowns from jittering; it ships the salla, Allah and jalla jalaluhu ligatures
(U+FDFA, U+FDF2, U+FDFB) and the Quranic honorific signs that Hadith text needs, which Readex lacks; and it is
static, so Flutter needs no variable-font plumbing. Hinting and unused tables are removed, Arabic is trimmed to a
curated set of Arabic, Persian, Urdu and Maghrebi letters, and two empty glyphs (U+202F, U+2009) are added so French
spacing before `; : ! ?` and inside guillemets stays in the font.

## Add an icon

Names are kebab-case and become `DeenIcons.camelCase`. Codepoints are assigned on first build and never change.

**From Phosphor.** Add `"my-name": { "source": "phosphor", "phosphor": "<upstream name>", "group": "ui", "keywords": [...] }`
to `icons/icons.json` (add `"rtl": "mirror"` if it points left or right), then run
`scripts/import-phosphor.sh <unpacked phosphor-icons/core at the version icons.json pins>`.

**Custom.**

1. Copy any file from `icons/draw/` to `icons/draw/my-name.svg` and draw with strokes only: `viewBox="0 0 256 256"`,
   `stroke-width="8"`, round caps and joins (already set on the `<g>`), `fill="none"`. No transforms, no groups
   with transforms. Keep stroke centrelines at least 20 units apart so neighbouring strokes stay separate at
   24px; a filled dot is a circle of radius 8 with `fill="currentColor" stroke="none"`.
2. `scripts/outline-icons.sh my-name` writes `icons/src/my-name.svg` (Skia strokes, unions, writes one filled path).
3. Add `"my-name": { "source": "muslimn", "group": "ui", "keywords": [...] }` to `icons/icons.json`.
4. `scripts/build-icons.sh` then `scripts/build-specimen.sh`. Open the specimen and look at it at 16, 24 and 32 and
   in RTL before committing `draw/`, `src/`, `dist/`, `codepoints.json`, `icons.json`, `specimen.html`.

**Remove an icon.** Delete its files and `icons.json` entry, then move its line from `codepoints` to `retired`
in `icons/codepoints.json` so the number is never reused. The build refuses anything else.

## Rebuild

```sh
cd design
pnpm install --frozen-lockfile                 # Node >= 22; compiles ttf2woff2 once
pip install -r requirements.txt                # fonttools, brotli, skia-pathops
scripts/build-icons.sh                         # icons/dist + codepoints.json (append only)
scripts/build-specimen.sh                      # icon grid and tokens inside specimen.html
scripts/outline-icons.sh                       # only after editing icons/draw
scripts/build-fonts.sh                         # fonts/dist, downloads and verifies the pinned archives
```

All of it is deterministic: rebuilding twice leaves no diff (the one non-determinism in fantasticon, glob order,
is fixed by `patches/fantasticon@4.1.0.patch`).

## CI check

`scripts/check.sh` fails if any generated file is stale: `build-icons.sh --check` (font, codepoint map, CSS, Dart,
`codepoints.json` against `src/`, `icons.json`), `build-specimen.sh --check`, and `outline-icons.sh --check`
(`src/` against `draw/`, by area and bounds so float noise across platforms cannot cause a false failure).

```yaml
design:
  runs-on: ubuntu-latest
  steps:
    - uses: actions/checkout@v4
    - uses: pnpm/action-setup@v4
      with: { package_json_file: design/package.json }
    - uses: actions/setup-node@v4
      with: { node-version: 22, cache: pnpm, cache-dependency-path: design/pnpm-lock.yaml }
    - uses: actions/setup-python@v5
      with: { python-version: "3.12" }
    - run: pnpm install --frozen-lockfile && pip install -r requirements.txt
      working-directory: design
    - run: REQUIRE_PY=1 bash scripts/check.sh
      working-directory: design
```

The font build (`build-fonts.sh`) needs the network and is not part of the check; the committed `fonts/dist` is
verified against the sha256 pins whenever it is rebuilt.

## Known limits

- 0.5px strokes at 16px blur on 1x screens. Use 20 or 24 there; 16 is for 2x and up (tokens: `minSizeOn1xScreens`).
- Thin only: there is no filled variant, so toggled states (bookmarked, favourite) change colour, not shape.
- `play` is flagged to mirror, per the brief; remove `"rtl"` from it in `icons.json` if the player should keep a
  right-pointing triangle in RTL.
- `post` table of the icon font carries glyph names generated by svg2ttf (fontTools prints "2 extra bytes in
  post.stringData" when it opens it); harmless.
- Quran sample text in the specimen is for typography only; the app must take verified text from its Quran pack.

## Licenses

Phosphor glyphs: MIT. Amiri Quran: OFL 1.1. Deen Sans (from IBM Plex Sans Arabic): OFL 1.1, renamed because of the
Reserved Font Name. Muslimn's own glyphs, scripts and tokens follow the repository license. Details, versions and
hashes: [`THIRD_PARTY.md`](THIRD_PARTY.md), [`fonts/SOURCES.md`](fonts/SOURCES.md).

## App icon

`app-icon/make_app_icon.py` draws the app icon and the Android status-bar glyph: the letter مٌ (Deen Sans) on a blue gradient. Run it, then `dart run flutter_launcher_icons` in `app/`.
