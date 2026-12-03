// Generates conformance/hijri.json from ICU's `islamic-civil` calendar (the tabular civil calendar
// muslimn-core implements), through Node's built-in Intl. Run: pnpm run gen:hijri
// ICU's civil calendar is pure arithmetic, so regenerating is byte-identical on any Node 22+.
import { writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const OUT = join(dirname(fileURLToPath(import.meta.url)), '..');
const fmt = new Intl.DateTimeFormat('en-u-ca-islamic-civil', {
  year: 'numeric', month: 'numeric', day: 'numeric', timeZone: 'UTC',
});
const hijri = (ms) => {
  const p = Object.fromEntries(fmt.formatToParts(new Date(ms)).map((x) => [x.type, x.value]));
  return [Number(p.relatedYear ?? p.year), Number(p.month), Number(p.day)];
};

const DAY = 86_400_000;
const start = Date.UTC(1583, 9, 15); // 1583-10-15, the first supported Gregorian day
const end = Date.UTC(2200, 11, 31);
// A stride coprime to 7, 29, 30 and 354 walks every weekday, day of month and month of year.
const STRIDE = 211;

const cases = [];
const add = (ms) => {
  const d = new Date(ms);
  cases.push([d.getUTCFullYear(), d.getUTCMonth() + 1, d.getUTCDate(), ...hijri(ms)]);
};
for (let t = start; t <= end; t += STRIDE * DAY) add(t);
// Every day around the year boundaries of 1446-1449 AH, where leap days and month rollovers bite.
for (let t = Date.UTC(2024, 5, 1); t <= Date.UTC(2027, 7, 31); t += DAY) {
  const [, m, d] = hijri(t);
  if ((m === 12 && d >= 28) || (m === 1 && d <= 2) || d === 30 || d === 1) add(t);
}
cases.sort((a, b) => a[0] - b[0] || a[1] - b[1] || a[2] - b[2]);
const unique = cases.filter((c, i) => i === 0 || c.join() !== cases[i - 1].join());

writeFileSync(join(OUT, 'hijri.json'), JSON.stringify({
  source: 'ICU islamic-civil via Node Intl',
  columns: ['gregorian_year', 'gregorian_month', 'gregorian_day', 'hijri_year', 'hijri_month', 'hijri_day'],
  note: 'Tabular civil calendar: a rule, not an announcement. Real local dates can differ by a day.',
  cases: unique,
}) + '\n');
console.log(`wrote ${unique.length} Hijri vectors`);
