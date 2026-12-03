import 'package:flutter/widgets.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../l10n/app_localizations.dart';
import '../data/models.dart';
import '../data/settings.dart';
import 'theme.dart';

/// The prayer's name in [l10n]'s language. Also used where no widget tree is around (reminders,
/// the macOS menu bar title).
String prayerNameOf(L10n l10n, Prayer p) => switch (p) {
  Prayer.fajr => l10n.prayerFajr,
  Prayer.sunrise => l10n.prayerSunrise,
  Prayer.dhuhr => l10n.prayerDhuhr,
  Prayer.asr => l10n.prayerAsr,
  Prayer.maghrib => l10n.prayerMaghrib,
  Prayer.isha => l10n.prayerIsha,
};

/// "2 h 30 min" or "45 min" in [l10n]'s language, rounded up to the next minute so a countdown
/// never reads 0 early. Digits are left as written; the caller applies the person's numerals.
String durationOf(L10n l10n, Duration d) {
  final minutes = (d.inSeconds / 60).ceil().clamp(0, 100000);
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return h > 0 ? l10n.durHM(h, m) : l10n.durM(m);
}

/// Text that depends on the language: numerals, clock, durations and prayer names.
extension MuslimnFormat on BuildContext {
  L10n get l10n => L10n.of(this);

  /// The language code the app is showing (`ar`, `fr` or `en`).
  String get languageCode => Localizations.localeOf(this).languageCode;

  String prayerName(Prayer p) => prayerNameOf(l10n, p);

  /// `HH:mm`, or `h:mm AM` when [use24h] is false.
  String clock(DateTime t, {required bool use24h}) {
    final theme = muslimn;
    final mm = t.minute.toString().padLeft(2, '0');
    if (use24h) return theme.digits('${t.hour.toString().padLeft(2, '0')}:$mm');
    final h12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final suffix = t.hour < 12 ? l10n.am : l10n.pm;
    return theme.digits('$h12:$mm $suffix');
  }

  /// "2 h 30 min" or "45 min", rounded up to the next minute so a countdown never reads 0 early.
  String duration(Duration d) => muslimn.digits(durationOf(l10n, d));

  String methodName(String id) => switch (id) {
    'algeria' => l10n.methodAlgeria,
    'muslim_world_league' => l10n.methodMuslimWorldLeague,
    'egyptian' => l10n.methodEgyptian,
    'karachi' => l10n.methodKarachi,
    'umm_al_qura' => l10n.methodUmmAlQura,
    'dubai' => l10n.methodDubai,
    'kuwait' => l10n.methodKuwait,
    'qatar' => l10n.methodQatar,
    'singapore' => l10n.methodSingapore,
    'tehran' => l10n.methodTehran,
    'turkey' => l10n.methodTurkey,
    'moonsighting_committee' => l10n.methodMoonsighting,
    'north_america' => l10n.methodNorthAmerica,
    _ => id,
  };

  /// The surah's name in the app language: Arabic in Arabic, the usual transliteration otherwise.
  String surahName(Surah s) => languageCode == 'ar' ? s.nameAr : s.nameTranslit;

  String revelationName(Revelation r) =>
      r == Revelation.meccan ? l10n.meccan : l10n.medinan;

  /// Localized place name, with Latin as the fallback.
  String placeName(Place p) => p.name(languageCode);

  String themeName(ThemeChoice c) => switch (c) {
    ThemeChoice.system => l10n.themeSystem,
    ThemeChoice.light => l10n.themeLight,
    ThemeChoice.dark => l10n.themeDark,
  };

  /// "Wednesday 2 December" in the app language, for a date at the place.
  /// A reader-friendly name for a pack license id: `LicenseRef-Tanzil-CC-BY-3.0-verbatim` becomes
  /// `CC BY 3.0, verbatim copies only`. Unknown ids are shown as they are.
  String licenseName(String id) {
    final match = RegExp(r'CC-BY(?:-([0-9.]+))?').firstMatch(id);
    if (match == null) return id.replaceFirst('LicenseRef-', '');
    final version = match.group(1);
    final base = version == null ? 'CC BY' : 'CC BY $version';
    return id.toLowerCase().contains('verbatim')
        ? '$base, ${l10n.licenseVerbatim}'
        : base;
  }

  /// An angle such as `18°`, `19.5°` or `+2.2°` in the user's digits. It sits in a left-to-right
  /// isolate so the degree sign stays on the right of the number inside Arabic text.
  String degrees(num value, {bool signed = false}) {
    final magnitude = value.abs();
    final text = magnitude == magnitude.roundToDouble()
        ? magnitude.toInt().toString()
        : magnitude.toStringAsFixed(1);
    final sign = signed
        ? (value < 0 ? '\u2212' : '+')
        : (value < 0 ? '\u2212' : '');
    return '\u2066${muslimn.digits('$sign$text')}\u00B0\u2069';
  }

  /// `21 Jumada al-thani 1448 AH` in the app language and the user's digits.
  String hijriDate(HijriDate d) {
    final months = _hijriMonths[languageCode] ?? _hijriMonths['en']!;
    final year = muslimn.digits(d.year.toString());
    return '${muslimn.number(d.day)} ${months[d.month - 1]} $year ${l10n.hijriYearSuffix}';
  }

  /// Weekday, day and month: `Wed 2 Dec`.
  String shortDate(tz.TZDateTime d) {
    final names = _weekdaysShort[languageCode] ?? _weekdaysShort['en']!;
    final months = _monthsShort[languageCode] ?? _monthsShort['en']!;
    return '${names[d.weekday % 7]} ${muslimn.number(d.day)} ${months[d.month - 1]}';
  }

  String longDate(tz.TZDateTime d) {
    final names = _weekdays[languageCode] ?? _weekdays['en']!;
    final months = _months[languageCode] ?? _months['en']!;
    final weekday = names[d.weekday % 7];
    final month = months[d.month - 1];
    final day = muslimn.number(d.day);
    return switch (languageCode) {
      'en' => '$weekday $day $month',
      _ => '$weekday $day $month ${muslimn.digits(d.year.toString())}',
    };
  }
}

const _weekdaysAr = [
  'الأحد',
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
];
// Algerian month names (جانفي, فيفري…), the ones the target audience reads daily.
const _monthsAr = [
  'جانفي',
  'فيفري',
  'مارس',
  'أفريل',
  'ماي',
  'جوان',
  'جويلية',
  'أوت',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];
const _weekdays = {
  'en': [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ],
  'fr': [
    'dimanche',
    'lundi',
    'mardi',
    'mercredi',
    'jeudi',
    'vendredi',
    'samedi',
  ],
  'ar': _weekdaysAr,
};

const _months = {
  'en': [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ],
  'fr': [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ],
  'ar': _monthsAr,
};

const _weekdaysShort = {
  'en': ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],
  'fr': ['dim.', 'lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.'],
  'ar': _weekdaysAr,
};
const _monthsShort = {
  'en': [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ],
  'fr': [
    'janv.',
    'févr.',
    'mars',
    'avr.',
    'mai',
    'juin',
    'juil.',
    'août',
    'sept.',
    'oct.',
    'nov.',
    'déc.',
  ],
  'ar': _monthsAr,
};

// The twelve Hijri months. Arabic and French follow ICU's names for the calendar; English uses
// the common transliterations.
const _hijriMonths = {
  'en': [
    'Muharram',
    'Safar',
    'Rabi’ al-awwal',
    'Rabi’ al-thani',
    'Jumada al-ula',
    'Jumada al-thani',
    'Rajab',
    'Sha’ban',
    'Ramadan',
    'Shawwal',
    'Dhu al-Qa’dah',
    'Dhu al-Hijjah',
  ],
  'fr': [
    'mouharram',
    'safar',
    'rabia al-awwal',
    'rabia ath-thani',
    'joumada al-oula',
    'joumada ath-thania',
    'rajab',
    'chaabane',
    'ramadan',
    'chawwal',
    'dhou al-qi’da',
    'dhou al-hijja',
  ],
  'ar': [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ],
};
