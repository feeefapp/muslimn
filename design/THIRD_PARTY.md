# Third-party material in `design/`

Shipped (these end up in the app or on the web):

| Name | Version | License | Where from | sha256 of what was used | Kept at |
|---|---|---|---|---|---|
| Phosphor Icons core, "thin" weight (61 glyphs, copied unmodified) | tag v2.0.8 (its package.json still says 2.0.7) | MIT, Copyright (c) 2023 Phosphor Icons | https://github.com/phosphor-icons/core, `https://github.com/phosphor-icons/core/archive/refs/tags/v2.0.8.tar.gz` | tarball `8b4dd9afb96b50c92a613f5786af6a7dcff6e416442c42c12ed831cea050a698` | `icons/LICENSE-phosphor` |
| Amiri Quran (full, hinting removed) | 1.003 | SIL OFL 1.1, no Reserved Font Name | https://github.com/aliftype/amiri/releases/download/1.003/Amiri-1.003.zip | archive `81af0aff7d2086d8af24cea7202f7546130997982534691373485cd96744d05e`, `AmiriQuran.ttf` `e2a47644762d16bdfb6d33e0d8db8c6ff30beae84150ef5a705316bbd829455c` | `fonts/amiri-quran/OFL.txt` |
| IBM Plex Sans Arabic, subset and renamed **Deen Sans** (ExtraLight, Light, Medium) | release @ibm/plex-sans-arabic@1.1.0 (files: Version 1.005) | SIL OFL 1.1, Reserved Font Name "Plex" | https://github.com/IBM/plex/releases/download/%40ibm%2Fplex-sans-arabic%401.1.0/ibm-plex-sans-arabic.zip | archive `f03915581aea37d82792c188b08064023a73494d679b8e19f85f5971db714013`; TTFs ExtraLight `9aa2b0e05f0a19ddf7ea6b05ca20ec040c06d94c27108ff1913b528575724e00`, Light `33290a15a3563330dd41168b7b14ab8e45f961ccbe20a5c83d0a0c94d1cd4b6c`, Medium `eef162792cf2a6ba5af7943af9f86843b1286ab67aaf615c18c07fd8e97a4a90` | `fonts/deen-sans/OFL.txt` |

Original Muslimn work (follows the repository license once one is chosen): the nine custom glyphs (`qibla`, `kaaba`,
`mosque`, `rub-el-hizb`, `prayer-rug`, `tasbih`, `rehal`, `sunrise`, `sunset`), the icon metadata, tokens, scripts and
specimen. The custom glyphs are drawn with Phosphor's thin recipe (256 grid, 8-unit round stroke) but share no
geometry with any Phosphor icon.

Build tools (not shipped; exact versions pinned in `package.json`, `pnpm-lock.yaml`, `requirements.txt`):

| Tool | Version | License | Used for |
|---|---|---|---|
| fantasticon | 4.1.0 (plus a one-line patch, `patches/fantasticon@4.1.0.patch`, that sorts its input files so output bytes do not depend on filesystem order) | MIT | SVG to TTF glyph generation |
| svgicons2svgfont, svg2ttf (dependencies of fantasticon) | 15.0.1, 6.1.0 | MIT | SVG font and TTF writing |
| ttf2woff2 | 8.0.1 | MIT | icon font WOFF2 |
| fonttools | 4.63.0 | MIT | font subsetting (`pyftsubset`, i.e. `fontTools.subset`), renaming, WOFF2 for text fonts |
| brotli | 1.2.1 | MIT | WOFF2 compression |
| skia-pathops | 0.9.2 | BSD-3-Clause | stroke-to-outline conversion for custom icons |

Read-only references used during selection and testing, nothing from them is shipped: Readex Pro 1.205 (OFL,
Google Fonts commit `fd3e41b2153d0bcd000a5ccac5f083a10a9e800c6ebe341ef033c52da7924fe1`, file sha256
`268bba7e1e8f3b14d798b3fb0e40ebaa3fc39308c9ac0020e2faf6df181cc30e`), uharfbuzz 0.57.0 (Apache-2.0, shaping comparison).
