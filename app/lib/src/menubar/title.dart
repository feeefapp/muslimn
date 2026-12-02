import 'dart:ui' show Locale;

import '../../l10n/app_localizations.dart';
import '../data/prayer_service.dart';
import '../data/settings.dart';
import '../engine/engine.dart';
import '../ui/format.dart' show durationOf, prayerNameOf;
import '../ui/theme.dart' show arabicIndicDigitsOf;

/// The app's language for text made outside the widget tree: the person's choice, else the
/// device's when the app speaks it, else English.
L10n menuBarL10n(Settings settings, Locale device) {
  final code = settings.language ?? device.languageCode;
  final supported = L10n.supportedLocales.any((l) => l.languageCode == code);
  return lookupL10n(Locale(supported ? code : 'en'));
}

/// What the menu bar writes beside the icon: the next prayer and the time left ("Fajr in 8 h 59
/// min"). Null when there is nothing to say yet: no place chosen, or a polar day without times.
///
/// This runs on a timer in an engine that has no window, so it uses no widgets, only the same
/// strings and numerals the app uses.
({String title, String tooltip})? menuBarTitle({
  required Settings settings,
  required PrayerService prayer,
  required DateTime now,
  required Locale device,
}) {
  final place = settings.place;
  if (place == null) return null;
  final PrayerSchedule schedule;
  try {
    schedule = prayer.schedule(
      place: place,
      now: now,
      method: settings.method,
      hanafiAsr: settings.hanafiAsr,
    );
  } on EngineException {
    return null;
  }
  final l10n = menuBarL10n(settings, device);
  final arabic = l10n.localeName == 'ar';
  String digits(String text) =>
      arabic && settings.arabicIndicDigits ? arabicIndicDigitsOf(text) : text;

  final next = schedule.next(now);
  final name = prayerNameOf(l10n, next.prayer);
  final left = digits(
    l10n.inDuration(durationOf(l10n, next.at.difference(now))),
  );
  final clock = _clock(
    next.at,
    use24h: settings.use24h,
    l10n: l10n,
    digits: digits,
  );
  return (title: '$name $left', tooltip: '$name $clock');
}

String _clock(
  DateTime t, {
  required bool use24h,
  required L10n l10n,
  required String Function(String) digits,
}) {
  final mm = t.minute.toString().padLeft(2, '0');
  if (use24h) return digits('${t.hour.toString().padLeft(2, '0')}:$mm');
  final h12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return digits('$h12:$mm ${t.hour < 12 ? l10n.am : l10n.pm}');
}
