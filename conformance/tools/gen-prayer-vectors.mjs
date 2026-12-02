// Generates conformance/prayer-times.json and conformance/qibla.json with the `adhan` reference
// library (pinned in package.json). Run: pnpm install && pnpm run gen:prayer
// Regenerating must produce a byte-identical file; CI checks that.
import {
  Coordinates, CalculationMethod, CalculationParameters, PrayerTimes, SunnahTimes, Qibla,
  Madhab, HighLatitudeRule, Rounding,
} from 'adhan';
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

if (new Date().getTimezoneOffset() !== 0) throw new Error('run with TZ=UTC (pnpm run gen:prayer)');

const ADHAN_VERSION = JSON.parse(readFileSync(join(dirname(fileURLToPath(import.meta.url)), 'package.json'), 'utf8')).devDependencies.adhan;
const OUT = join(dirname(fileURLToPath(import.meta.url)), '..');

// name, lat, lon, IANA zone (only used to print readable local times), default method id.
const CITIES = [
  ['Algiers', 36.7538, 3.0588, 'Africa/Algiers', 'algeria'],
  ['Oran', 35.6911, -0.6417, 'Africa/Algiers', 'algeria'],
  ['Constantine', 36.365, 6.6147, 'Africa/Algiers', 'algeria'],
  ['Annaba', 36.9, 7.7667, 'Africa/Algiers', 'algeria'],
  ['Ghardaia', 32.4909, 3.6735, 'Africa/Algiers', 'algeria'],
  ['Tamanrasset', 22.785, 5.5228, 'Africa/Algiers', 'algeria'],
  ['Mecca', 21.4225, 39.8262, 'Asia/Riyadh', 'umm_al_qura'],
  ['Medina', 24.4686, 39.6142, 'Asia/Riyadh', 'umm_al_qura'],
  ['Riyadh', 24.7136, 46.6753, 'Asia/Riyadh', 'umm_al_qura'],
  ['Cairo', 30.0444, 31.2357, 'Africa/Cairo', 'egyptian'],
  ['Casablanca', 33.5731, -7.5898, 'Africa/Casablanca', 'muslim_world_league'],
  ['Tunis', 36.8065, 10.1815, 'Africa/Tunis', 'muslim_world_league'],
  ['Istanbul', 41.0082, 28.9784, 'Europe/Istanbul', 'turkey'],
  ['Dubai', 25.2048, 55.2708, 'Asia/Dubai', 'dubai'],
  ['Karachi', 24.8607, 67.0011, 'Asia/Karachi', 'karachi'],
  ['Jakarta', -6.2088, 106.8456, 'Asia/Jakarta', 'singapore'],
  ['Kuala Lumpur', 3.139, 101.6869, 'Asia/Kuala_Lumpur', 'singapore'],
  ['Singapore', 1.3521, 103.8198, 'Asia/Singapore', 'singapore'],
  ['Tehran', 35.6892, 51.389, 'Asia/Tehran', 'tehran'],
  ['London', 51.5074, -0.1278, 'Europe/London', 'muslim_world_league'],
  ['Paris', 48.8566, 2.3522, 'Europe/Paris', 'muslim_world_league'],
  ['Marseille', 43.2965, 5.3698, 'Europe/Paris', 'muslim_world_league'],
  ['New York', 40.7128, -74.006, 'America/New_York', 'north_america'],
  ['Toronto', 43.6532, -79.3832, 'America/Toronto', 'north_america'],
  ['Sydney', -33.8688, 151.2093, 'Australia/Sydney', 'muslim_world_league'],
  ['Johannesburg', -26.2041, 28.0473, 'Africa/Johannesburg', 'muslim_world_league'],
  ['Sao Paulo', -23.5505, -46.6333, 'America/Sao_Paulo', 'muslim_world_league'],
  ['Oslo', 59.9139, 10.7522, 'Europe/Oslo', 'muslim_world_league'],
  ['Reykjavik', 64.1466, -21.9426, 'Atlantic/Reykjavik', 'muslim_world_league'],
  ['Tromso', 69.6492, 18.9553, 'Europe/Oslo', 'muslim_world_league'],
  ['Auckland', -36.8485, 174.7633, 'Pacific/Auckland', 'muslim_world_league'],
  ['Honolulu', 21.3069, -157.8583, 'Pacific/Honolulu', 'muslim_world_league'],
  ['Anchorage', 61.2181, -149.9003, 'America/Anchorage', 'muslim_world_league'],
];
const DATES = ['2026-03-20', '2026-06-21', '2026-09-23', '2026-12-02', '2026-12-21', '2028-02-29'];

const METHODS = {
  algeria: () => new CalculationParameters('Other', 18, 17), // adhan has no Algeria method
  muslim_world_league: CalculationMethod.MuslimWorldLeague,
  egyptian: CalculationMethod.Egyptian,
  karachi: CalculationMethod.Karachi,
  umm_al_qura: CalculationMethod.UmmAlQura,
  dubai: CalculationMethod.Dubai,
  kuwait: CalculationMethod.Kuwait,
  qatar: CalculationMethod.Qatar,
  singapore: CalculationMethod.Singapore,
  tehran: CalculationMethod.Tehran,
  turkey: CalculationMethod.Turkey,
  north_america: CalculationMethod.NorthAmerica,
};

const unix = (d) => Math.floor(d.getTime() / 1000);
const KEYS = ['fajr', 'sunrise', 'dhuhr', 'asr', 'sunset', 'maghrib', 'isha'];

function localHm(seconds, zone) {
  return new Intl.DateTimeFormat('en-GB', {
    timeZone: zone, hour: '2-digit', minute: '2-digit', hour12: false,
  }).format(new Date(seconds * 1000));
}

function build(city, date, methodId, { asr = 'standard', highLat = 'middle' } = {}) {
  const [name, lat, lon, zone] = city;
  const [y, m, d] = date.split('-').map(Number);
  const when = new Date(Date.UTC(y, m - 1, d));
  const coords = new Coordinates(lat, lon);
  const make = (rounding) => {
    const p = METHODS[methodId]();
    p.madhab = asr === 'hanafi' ? Madhab.Hanafi : Madhab.Shafi;
    p.highLatitudeRule = highLat === 'recommended'
      ? HighLatitudeRule.recommended(coords)
      : { middle: HighLatitudeRule.MiddleOfTheNight, seventh: HighLatitudeRule.SeventhOfTheNight, twilight: HighLatitudeRule.TwilightAngle }[highLat];
    p.rounding = rounding;
    return new PrayerTimes(coords, when, p);
  };
  const base = { id: `${name.toLowerCase().replace(/ /g, '-')}-${date}-${methodId}${asr === 'hanafi' ? '-hanafi' : ''}${highLat === 'middle' ? '' : `-${highLat}`}`,
    city: name, latitude: lat, longitude: lon, date, method: methodId, asr, high_latitude: highLat };
  const exact = make(Rounding.None);
  if (KEYS.some((k) => Number.isNaN(exact[k].getTime()))) return { ...base, error: 'polar' };
  const nearest = make(Rounding.Nearest);
  const sunnah = new SunnahTimes(nearest);
  return {
    ...base,
    exact: Object.fromEntries(KEYS.map((k) => [k, unix(exact[k])])),
    nearest: Object.fromEntries(KEYS.map((k) => [k, unix(nearest[k])])),
    local_nearest: Object.fromEntries(KEYS.map((k) => [k, localHm(unix(nearest[k]), zone)])),
    sunnah: { middle_of_the_night: unix(sunnah.middleOfTheNight), last_third_of_the_night: unix(sunnah.lastThirdOfTheNight) },
  };
}

const cases = [];
for (const city of CITIES) for (const date of DATES) {
  const high = Math.abs(city[1]) > 48 ? 'recommended' : 'middle';
  cases.push(build(city, date, city[4], { highLat: high }));
}
// Every method in Algiers across the seasons, Hanafi Asr in a few places, each high-latitude rule in Oslo.
const algiers = CITIES[0];
for (const id of Object.keys(METHODS)) for (const date of DATES.slice(0, 5)) {
  if (id !== 'algeria') cases.push(build(algiers, date, id));
}
for (const city of [algiers, CITIES[6], CITIES[19]]) for (const date of DATES.slice(0, 4)) {
  cases.push(build(city, date, city[4], { asr: 'hanafi', highLat: Math.abs(city[1]) > 48 ? 'recommended' : 'middle' }));
}
const oslo = CITIES.find((c) => c[0] === 'Oslo');
for (const highLat of ['middle', 'seventh', 'twilight']) for (const date of DATES.slice(0, 5)) {
  cases.push(build(oslo, date, 'muslim_world_league', { highLat }));
}

const lines = cases.map((c) => '    ' + JSON.stringify(c));
writeFileSync(join(OUT, 'prayer-times.json'),
  `{\n  "source": "adhan-js ${ADHAN_VERSION} (MIT), generated by conformance/tools/gen-prayer-vectors.mjs",\n` +
  `  "note": "exact = Rounding.None unix seconds (Rust must match within 1 s); nearest = Rounding.Nearest (Rust must match exactly except where exact is within 1 s of a 30 s boundary). Algeria uses adhan's custom 18/17 parameters: adhan has no Algeria method. polar = adhan returns NaN, Rust returns PolarDayOrNight.",\n` +
  `  "cases": [\n${lines.join(',\n')}\n  ]\n}\n`);

// Qibla: every city plus a coarse global grid.
const qibla = [];
for (const [name, lat, lon] of CITIES) qibla.push({ id: name.toLowerCase().replace(/ /g, '-'), latitude: lat, longitude: lon, bearing: Qibla(new Coordinates(lat, lon)) });
for (let lat = -60; lat <= 60; lat += 30) for (let lon = -150; lon <= 150; lon += 50) {
  qibla.push({ id: `grid-${lat}-${lon}`, latitude: lat, longitude: lon, bearing: Qibla(new Coordinates(lat, lon)) });
}
writeFileSync(join(OUT, 'qibla.json'),
  `{\n  "source": "adhan-js (MIT) Qibla(), Kaaba at 21.4225241, 39.8261818",\n  "tolerance_degrees": 0.0001,\n  "cases": [\n${qibla.map((q) => '    ' + JSON.stringify(q)).join(',\n')}\n  ]\n}\n`);
console.log(`prayer cases: ${cases.length}, polar: ${cases.filter((c) => c.error).length}, qibla: ${qibla.length}`);
