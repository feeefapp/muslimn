import 'package:timezone/timezone.dart' as tz;

import '../engine/engine.dart';
import 'models.dart';

/// Prayer times for one place and day, as instants in the place's own time zone.
class PrayerDay {
  PrayerDay({required this.times, required this.date});

  final Map<Prayer, tz.TZDateTime> times;

  /// `YYYY-MM-DD`, the civil date at the place.
  final String date;

  tz.TZDateTime operator [](Prayer p) => times[p]!;
}

/// Today's and tomorrow's times plus the night markers.
class PrayerSchedule {
  PrayerSchedule({
    required this.today,
    required this.tomorrow,
    required this.middleOfNight,
    required this.lastThirdOfNight,
    required this.location,
  });

  final PrayerDay today;
  final PrayerDay tomorrow;
  final tz.TZDateTime middleOfNight;
  final tz.TZDateTime lastThirdOfNight;
  final tz.Location location;

  /// The next prayer after [now] among the five obligatory ones (sunrise is a marker, not a
  /// prayer), or tomorrow's Fajr once Isha has passed.
  ({Prayer prayer, tz.TZDateTime at, bool tomorrow}) next(DateTime now) {
    for (final p in const [
      Prayer.fajr,
      Prayer.dhuhr,
      Prayer.asr,
      Prayer.maghrib,
      Prayer.isha,
    ]) {
      if (today[p].isAfter(now)) {
        return (prayer: p, at: today[p], tomorrow: false);
      }
    }
    return (prayer: Prayer.fajr, at: tomorrow[Prayer.fajr], tomorrow: true);
  }

  /// The prayer whose time it currently is (the latest one that has started), if any.
  Prayer? current(DateTime now) {
    Prayer? found;
    for (final p in const [
      Prayer.fajr,
      Prayer.dhuhr,
      Prayer.asr,
      Prayer.maghrib,
      Prayer.isha,
    ]) {
      if (!today[p].isAfter(now)) found = p;
    }
    return found;
  }
}

/// Computes prayer times through the Rust core and puts them in the place's time zone.
class PrayerService {
  PrayerService(this._engine);

  final Engine _engine;
  List<MethodInfo>? _methods;

  List<MethodInfo> methods() => _methods ??= [
    for (final m in _engine.call('prayer.methods') as List<dynamic>)
      MethodInfo.fromJson(m as Map<String, dynamic>),
  ];

  static String _dateKey(tz.TZDateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Times for the civil day at the place that contains [now].
  PrayerSchedule schedule({
    required Place place,
    required DateTime now,
    required String method,
    required bool hanafiAsr,
    Map<Prayer, int> adjustments = const {},
  }) {
    final location = tz.getLocation(place.timezone);
    final local = tz.TZDateTime.from(now, location);
    final answer = _engine.call('prayer.times', {
      'latitude': place.latitude,
      'longitude': place.longitude,
      'date': _dateKey(local),
      'method': method,
      if (hanafiAsr) 'asr': 'hanafi',
      if (adjustments.isNotEmpty)
        'adjustments': {
          for (final p in Prayer.values) p.name: adjustments[p] ?? 0,
        },
    }) as Map<String, dynamic>;

    tz.TZDateTime at(num seconds) => tz.TZDateTime.fromMillisecondsSinceEpoch(
      location,
      seconds.toInt() * 1000,
    );
    PrayerDay day(Map<String, dynamic> j) => PrayerDay(
      date: j['date'] as String,
      times: {for (final p in Prayer.values) p: at(j[p.name] as num)},
    );

    final sunnah = answer['sunnah'] as Map<String, dynamic>;
    return PrayerSchedule(
      today: day(answer['today'] as Map<String, dynamic>),
      tomorrow: day(answer['tomorrow'] as Map<String, dynamic>),
      middleOfNight: at(sunnah['middle_of_the_night'] as num),
      lastThirdOfNight: at(sunnah['last_third_of_the_night'] as num),
      location: location,
    );
  }

  Qibla qibla(Place place, DateTime now) => Qibla.fromJson(
    _engine.call('qibla.compute', {
      'latitude': place.latitude,
      'longitude': place.longitude,
      'date': _dateKey(tz.TZDateTime.from(now, tz.getLocation(place.timezone))),
    }) as Map<String, dynamic>,
  );

  /// The Hijri date of the civil day [date] (`YYYY-MM-DD`), moved by [adjust] days.
  HijriDate hijri(String date, {int adjust = 0}) => HijriDate.fromJson(
    _engine.call('hijri.from_gregorian', {
      'date': date,
      if (adjust != 0) 'adjust': adjust,
    }) as Map<String, dynamic>,
  );

  /// The Hijri date of the civil day at [place] that contains [now].
  HijriDate hijriOn(Place place, DateTime now, {int adjust = 0}) => hijri(
    _dateKey(tz.TZDateTime.from(now, tz.getLocation(place.timezone))),
    adjust: adjust,
  );
}
