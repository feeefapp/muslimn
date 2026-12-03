// Fills the generated regions of specimen.html (the icon grid and the tokens blob).
//
//   node scripts/build-specimen.mjs           rewrite specimen.html
//   node scripts/build-specimen.mjs --check   exit 1 if specimen.html is stale
//
// The page itself is hand written; only what sits between the <!--icons:...--> and
// <!--tokens:...--> markers is generated, so it stays a single file that works from file://.

import { readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const check = process.argv.includes('--check');
const page = path.join(root, 'specimen.html');

const read = async (f) => JSON.parse(await readFile(path.join(root, f), 'utf8'));
const meta = await read('icons/icons.json');
const { codepoints } = await read('icons/codepoints.json');
const tokens = await read('tokens.json');

const GROUPS = [
  ['time', 'Prayer and time'],
  ['islamic', 'Islamic'],
  ['reading', 'Reading'],
  ['ui', 'Interface'],
  ['direction', 'Direction'],
  ['media', 'Audio'],
  ['data', 'Data and state'],
];
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/"/g, '&quot;');

const icons = [];
for (const [key, title] of GROUPS) {
  const names = Object.keys(meta.icons).filter((n) => meta.icons[n].group === key).sort();
  if (!names.length) continue;
  icons.push(`<h3 lang="en" dir="ltr">${title}<small>${names.length}</small></h3>`, '<div class="grid">');
  for (const n of names) {
    const e = meta.icons[n];
    const cp = codepoints[n].toUpperCase();
    icons.push(
      '<figure class="cell">',
      `  <div class="row"><i class="di di-16 di-${n}"></i><i class="di di-24 di-${n}"></i><i class="di di-32 di-${n}"></i></div>`,
      `  <figcaption><b>${esc(n)}</b><small>U+${cp}${e.source === 'muslimn' ? ' · custom' : ''}</small>${e.rtl === 'mirror' ? '<em>mirrors</em>' : ''}</figcaption>`,
      '</figure>',
    );
  }
  icons.push('</div>');
}
const groupedNames = new Set(GROUPS.map(([k]) => k));
for (const [n, e] of Object.entries(meta.icons)) {
  if (!groupedNames.has(e.group)) throw new Error(`icon ${n} has unknown group ${e.group}`);
}

const region = (name, body) => ({ name, body });
const regions = [
  region('icons', icons.join('\n')),
  region('tokens', `<script type="application/json" id="tokens">${JSON.stringify(tokens).replace(/</g, '\\u003c')}</script>`),
];

let html = await readFile(page, 'utf8');
for (const { name, body } of regions) {
  const re = new RegExp(`(<!--${name}:start-->)[\\s\\S]*?(<!--${name}:end-->)`);
  if (!re.test(html)) throw new Error(`specimen.html is missing the <!--${name}:start--> / <!--${name}:end--> markers`);
  html = html.replace(re, (_, a, b) => `${a}\n${body}\n${b}`);
}

const have = await readFile(page, 'utf8');
if (check) {
  if (have !== html) {
    console.error('build-specimen: specimen.html is stale, run design/scripts/build-specimen.sh and commit');
    process.exit(1);
  }
  console.log('specimen up to date');
} else {
  if (have !== html) await writeFile(page, html);
  console.log(`specimen: ${Object.keys(meta.icons).length} icons, tokens v${tokens.version}`);
}
