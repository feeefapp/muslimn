// Builds the Muslimn icon font from icons/src/*.svg.
//
//   node scripts/build-icons.mjs            write icons/codepoints.json (append only) and icons/dist/*
//   node scripts/build-icons.mjs --check    write nothing; exit 1 if anything is out of date (CI)
//
// Inputs : icons/icons.json (names, rtl flags), icons/codepoints.json (stable codepoints),
//          icons/src/<name>.svg (filled glyph outlines on a 256 grid)
// Outputs: icons/dist/deen-icons.{ttf,woff2,json,css} and lib/deen_icons.dart
//
// The glyph generator is fantasticon (pinned, with a one-line patch that sorts its input so
// the glyph order, and therefore every byte, is identical on every machine).

import { generateFonts, FontAssetType } from 'fantasticon';
import ttf2woff2 from 'ttf2woff2';
import { mkdtemp, readFile, readdir, rm, writeFile, mkdir } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const icons = path.join(root, 'icons');
const src = path.join(icons, 'src');
const dist = path.join(icons, 'dist');
const check = process.argv.includes('--check');

const FONT = 'DeenIcons';
const FILE = 'deen-icons';
const FIRST_CODEPOINT = 0xe000;
const UNITS_PER_EM = 1024; // 256 grid x 4: stroke 8 -> 32 units, fine enough for integer TrueType coordinates
const NAME_RE = /^[a-z][a-z0-9]*(?:-[a-z0-9]+)*$/;
const DART_RESERVED = new Set([
  'abstract', 'as', 'assert', 'async', 'await', 'break', 'case', 'catch', 'class', 'const', 'continue',
  'covariant', 'default', 'deferred', 'do', 'dynamic', 'else', 'enum', 'export', 'extends', 'extension',
  'external', 'factory', 'false', 'final', 'finally', 'for', 'function', 'get', 'hide', 'if', 'implements',
  'import', 'in', 'interface', 'is', 'late', 'library', 'mixin', 'new', 'null', 'of', 'on', 'operator', 'part',
  'required', 'rethrow', 'return', 'set', 'show', 'static', 'super', 'switch', 'sync', 'this', 'throw', 'true',
  'try', 'typedef', 'var', 'void', 'while', 'with', 'yield',
]);

const fail = (msg) => {
  console.error(`build-icons: ${msg}`);
  process.exit(1);
};

const readJson = async (file) => JSON.parse(await readFile(file, 'utf8'));
const hex = (cp) => cp.toString(16).padStart(4, '0');
const camel = (name) => name.replace(/-([a-z0-9])/g, (_, c) => c.toUpperCase());

// ---- inputs ---------------------------------------------------------------------------------
const meta = await readJson(path.join(icons, 'icons.json'));
const cpFile = path.join(icons, 'codepoints.json');
const cpDoc = existsSync(cpFile) ? await readJson(cpFile) : { codepoints: {}, retired: {} };
const known = { ...cpDoc.codepoints };
const retired = { ...(cpDoc.retired ?? {}) };

const names = Object.keys(meta.icons).sort();
const files = (await readdir(src)).filter((f) => f.endsWith('.svg')).map((f) => f.slice(0, -4)).sort();

for (const n of names) {
  if (!NAME_RE.test(n)) fail(`icon name "${n}" must be kebab-case`);
  if (DART_RESERVED.has(camel(n))) fail(`icon name "${n}" is a Dart keyword; pick another name`);
  if (!files.includes(n)) fail(`icons.json lists "${n}" but icons/src/${n}.svg does not exist`);
}
for (const f of files) if (!names.includes(f)) fail(`icons/src/${f}.svg has no entry in icons.json`);
for (const n of Object.keys(known)) {
  if (!names.includes(n)) fail(`codepoints.json keeps "${n}" but the icon is gone: move it to "retired" so its codepoint is never reused`);
}
for (const n of names) {
  if (n in retired) fail(`"${n}" is retired in codepoints.json; choose a new name instead of reusing it`);
}

// Source SVG contract: filled outlines only, on the 256 grid (what Phosphor ships, what outline_icons.py writes).
for (const n of names) {
  const svg = await readFile(path.join(src, `${n}.svg`), 'utf8');
  if (!/viewBox="0 0 256 256"/.test(svg)) fail(`${n}.svg: viewBox must be "0 0 256 256"`);
  if (/\sstroke[\w-]*=|\stransform=|<g[\s>]|<(circle|ellipse|rect|line|polygon|polyline)\b/.test(svg)) {
    fail(`${n}.svg must be filled <path> outlines only; draw strokes in icons/draw and run scripts/outline-icons.sh`);
  }
  if (!/<path\b/.test(svg)) fail(`${n}.svg has no <path>`);
}

// ---- codepoints (append only) -----------------------------------------------------------------
const used = [...Object.values(known), ...Object.values(retired)].map((h) => parseInt(h, 16));
let next = Math.max(FIRST_CODEPOINT - 1, ...used) + 1;
const added = [];
for (const n of names) {
  if (n in known) continue;
  known[n] = hex(next);
  added.push(n);
  next += 1;
}
if (next > 0xf8ff) fail('out of private-use codepoints');
if (added.length && check) fail(`codepoints.json is missing ${added.join(', ')}: run scripts/build-icons.sh and commit`);

const byCodepoint = Object.entries(known).sort((a, b) => parseInt(a[1], 16) - parseInt(b[1], 16));
const cpOut = JSON.stringify({
  $comment: 'Append only. Never renumber or reuse: codepoints are baked into apps and saved UI. Removed icons move to "retired".',
  codepoints: Object.fromEntries(byCodepoint),
  retired,
}, null, 2) + '\n';

// ---- sfnt helpers --------------------------------------------------------------------------------
// svg2ttf writes OS/2 sTypoLineGap = 92 and usWinAscent = 1116 (ascent plus a 9% line gap). The glyphs sit
// exactly on the 1em box, so every platform must agree on 1024 up / 0 down: otherwise Windows GDI-style
// renderers push the icons 9% off-centre. Patch the three fields and fix the checksums.
const sum32 = (buf) => {
  let sum = 0;
  for (let i = 0; i < buf.length; i += 4) {
    const word = (buf[i] << 24 | (buf[i + 1] ?? 0) << 16 | (buf[i + 2] ?? 0) << 8 | (buf[i + 3] ?? 0)) >>> 0;
    sum = (sum + word) >>> 0;
  }
  return sum;
};
const normalizeMetrics = (input, ascent, descent) => {
  const buf = Buffer.from(input);
  const count = buf.readUInt16BE(4);
  const tables = {};
  for (let i = 0; i < count; i += 1) {
    const rec = 12 + i * 16;
    tables[buf.toString('latin1', rec, rec + 4)] = { rec, offset: buf.readUInt32BE(rec + 8), length: buf.readUInt32BE(rec + 12) };
  }
  const os2 = tables['OS/2'];
  const head = tables.head;
  if (!os2 || !head) fail('generated TTF has no OS/2 or head table');
  buf.writeInt16BE(ascent, os2.offset + 68); // sTypoAscender
  buf.writeInt16BE(-descent, os2.offset + 70); // sTypoDescender
  buf.writeInt16BE(0, os2.offset + 72); // sTypoLineGap
  buf.writeUInt16BE(ascent, os2.offset + 74); // usWinAscent
  buf.writeUInt16BE(descent, os2.offset + 76); // usWinDescent
  const padded = (t) => Buffer.concat([buf.subarray(t.offset, t.offset + t.length), Buffer.alloc((4 - (t.length % 4)) % 4)]);
  buf.writeUInt32BE(sum32(padded(os2)), os2.rec + 4);
  buf.writeUInt32BE(0, head.offset + 8);
  buf.writeUInt32BE(sum32(padded(head)), head.rec + 4);
  buf.writeUInt32BE((0xb1b0afba - sum32(buf)) >>> 0, head.offset + 8);
  return buf;
};

// ---- font -------------------------------------------------------------------------------------
const numeric = Object.fromEntries(byCodepoint.map(([n, h]) => [n, parseInt(h, 16)]));
const scratch = await mkdtemp(path.join(tmpdir(), 'deen-icons-'));
let results;
try {
  results = await generateFonts({
    inputDir: src,
    outputDir: scratch,
    name: FONT,
    fontTypes: [FontAssetType.TTF],
    assetTypes: [],
    codepoints: numeric,
    fontHeight: UNITS_PER_EM,
    descent: 0,
    normalize: true,
    formatOptions: {
      ttf: {
        ts: 0,
        version: '1.0',
        copyright: 'Muslimn icons. Phosphor Icons thin (MIT, Copyright (c) 2023 Phosphor Icons) plus original Muslimn glyphs.',
        description: 'Muslimn hairline icon font',
        url: 'https://github.com/phosphor-icons/core',
      },
    },
  }, false);
} finally {
  await rm(scratch, { recursive: true, force: true });
}
const ttf = normalizeMetrics(results.assetsOut.ttf, UNITS_PER_EM, 0);
const woff2 = Buffer.from(ttf2woff2(ttf));

// ---- codepoint map, css, dart -----------------------------------------------------------------
const jsonOut = JSON.stringify(Object.fromEntries(byCodepoint.map(([n, h]) => [n, parseInt(h, 16)])), null, 2) + '\n';

const mirrored = names.filter((n) => meta.icons[n].rtl === 'mirror');
const cssOut = [
  '/* GENERATED by design/scripts/build-icons.sh. Do not edit. */',
  '@font-face {',
  `  font-family: "${FONT}";`,
  `  src: url("./${FILE}.woff2") format("woff2"), url("./${FILE}.ttf") format("truetype");`,
  '  font-weight: 400;',
  '  font-style: normal;',
  '  font-display: block;',
  '}',
  '',
  '.di {',
  `  font-family: "${FONT}";`,
  '  font-style: normal;',
  '  font-weight: 400;',
  '  font-size: 24px;',
  '  line-height: 1;',
  '  display: inline-block;',
  '  flex: none;',
  '  vertical-align: middle;',
  '  text-rendering: geometricPrecision;',
  '  -webkit-font-smoothing: antialiased;',
  '  -moz-osx-font-smoothing: grayscale;',
  '}',
  '.di-16 { font-size: 16px; }',
  '.di-20 { font-size: 20px; }',
  '.di-24 { font-size: 24px; }',
  '.di-32 { font-size: 32px; }',
  '',
  '/* Directional icons flip in right-to-left (Flutter: matchTextDirection). .di-flip forces a flip, .di-keep cancels it. */',
  `${mirrored.map((n) => `.di-${n}:dir(rtl)`).join(',\n')} {`,
  '  transform: scaleX(-1);',
  '}',
  '.di-flip { transform: scaleX(-1); }',
  '.di-keep { transform: none !important; }',
  '',
  ...byCodepoint.map(([n, h]) => `.di-${n}::before { content: "\\${h}"; }`),
  '',
].join('\n');

const dartLines = [
  '// GENERATED CODE - DO NOT EDIT BY HAND.',
  '// Source: design/icons/icons.json + design/icons/codepoints.json. Rebuild: design/scripts/build-icons.sh',
  '',
  "import 'package:flutter/widgets.dart' show IconData;",
  '',
  "/// Muslimn's hairline icon set: Phosphor thin geometry on one 256-unit grid with an 8-unit stroke.",
  '///',
  '/// Depend on `muslimn_design` (path: ../design); the package registers the font itself, so the app',
  '/// declares nothing. Every icon names the package, so `Icon(DeenIcons.qibla)` just works.',
  '///',
  '/// Icons marked "Mirrors" use `matchTextDirection`, so they flip by themselves in',
  '/// right-to-left layouts.',
  'abstract final class DeenIcons {',
];
for (const [n, h] of byCodepoint) {
  const rtl = meta.icons[n].rtl === 'mirror';
  const kw = (meta.icons[n].keywords ?? []).slice(0, 3).join(', ');
  dartLines.push(`  /// \`${n}\` (U+${h.toUpperCase()}).${rtl ? ' Mirrors in right-to-left.' : ''}${kw ? ` Also: ${kw}.` : ''}`);
  // Laid out exactly as `dart format` would, so a repo-wide format check stays green.
  dartLines.push(
    `  static const IconData ${camel(n)} = IconData(`,
    `    0x${h},`,
    `    fontFamily: '${FONT}',`,
    "    fontPackage: 'muslimn_design',",
    `    matchTextDirection: ${rtl},`,
    '  );',
    '',
  );
}
dartLines.pop();
dartLines.push('}', '');
const dartOut = dartLines.join('\n');

// ---- write or verify ----------------------------------------------------------------------------
const outputs = [
  [path.join(dist, `${FILE}.ttf`), ttf],
  [path.join(dist, `${FILE}.woff2`), woff2],
  [path.join(dist, `${FILE}.json`), jsonOut],
  [path.join(dist, `${FILE}.css`), cssOut],
  [path.join(root, 'lib', 'deen_icons.dart'), dartOut],
  [cpFile, cpOut],
];
const same = async (file, content) => {
  if (!existsSync(file)) return false;
  const have = await readFile(file);
  return have.equals(Buffer.isBuffer(content) ? content : Buffer.from(content));
};

if (check) {
  const stale = [];
  for (const [file, content] of outputs) if (!(await same(file, content))) stale.push(path.relative(root, file));
  if (stale.length) fail(`out of date, run design/scripts/build-icons.sh and commit:\n  ${stale.join('\n  ')}`);
  console.log(`icons up to date (${names.length} icons, ttf ${ttf.length} B, woff2 ${woff2.length} B)`);
} else {
  await mkdir(dist, { recursive: true });
  await mkdir(path.join(root, 'lib'), { recursive: true });
  for (const [file, content] of outputs) await writeFile(file, content);
  if (added.length) console.log(`new codepoints: ${added.map((n) => `${n}=U+${known[n].toUpperCase()}`).join(' ')}`);
  console.log(`built ${names.length} icons: ttf ${ttf.length} B, woff2 ${woff2.length} B`);
}
