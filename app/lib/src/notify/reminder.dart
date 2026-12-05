import 'package:timezone/timezone.dart' as tz;

import '../data/models.dart';
import '../data/prayer_service.dart';

/// The adhkar a person can ask to be reminded of. Each is anchored on a prayer and fires
/// [adhkarDelay] minutes after it: the morning adhkar after Fajr, the evening ones after Asr.
enum AdhkarKind {
  morning(Prayer.fajr),
  evening(Prayer.asr);

  const AdhkarKind(this.after);

  /// The prayer this reminder follows.
  final Prayer after;
}

/// Minutes after the prayer at which an adhkar reminder fires.
const adhkarDelay = 15;

/// One notification to show: which prayer, when, and where (for the text). An adhkar reminder is
/// a reminder with [adhkar] set; [prayer] is then the prayer it follows.
class Reminder {
  const Reminder({
    required this.id,
    required this.prayer,
    required this.at,
    required this.placeName,
    required this.lead,
    this.adhkar,
  });

  /// Which adhkar this is a reminder for; null for a prayer reminder.
  final AdhkarKind? adhkar;

  /// Stable per place-day and prayer, so rescheduling replaces rather than duplicates.
  final int id;
  final Prayer prayer;

  /// When the notification fires: the prayer time minus the lead.
  final tz.TZDateTime at;
  final String placeName;

  /// Minutes before the prayer; 0 means at the prayer time.
  final int lead;

  @override
  bool operator ==(Object other) =>
      other is Reminder &&
      other.id == id &&
      other.prayer == prayer &&
      other.at == at &&
      other.placeName == placeName &&
      other.lead == lead &&
      other.adhkar == adhkar;

  @override
  int get hashCode => Object.hash(id, prayer, at, placeName, lead, adhkar);

  @override
  String toString() =>
      'Reminder(${adhkar?.name ?? prayer.name} $at lead $lead)';
}

/// The prayers a person can ask to be reminded of. Sunrise is a marker, not a prayer, but some
/// people want to know when Fajr ends, so it is offered and off by default.
const reminderPrayers = [
  Prayer.fajr,
  Prayer.sunrise,
  Prayer.dhuhr,
  Prayer.asr,
  Prayer.maghrib,
  Prayer.isha,
];

/// Lead choices in minutes.
const reminderLeads = [0, 5, 10, 15, 30];

/// Works out which notifications to schedule for the next days.
///
/// The app does no background work, so notifications are scheduled ahead each time it opens or a
/// setting changes. iOS keeps at most 64 pending notifications; the window shrinks as more prayers
/// are enabled so the schedule always fits, and at five prayers it covers about twelve days.
class ReminderPlanner {
  ReminderPlanner(this._service, {this.maxPending = 60, this.maxDays = 14});

  final PrayerService _service;
  final int maxPending;
  final int maxDays;

  List<Reminder> plan({
    required Place place,
    required DateTime now,
    required String method,
    required bool hanafiAsr,
    required Set<Prayer> prayers,
    required int lead,
    required String placeName,
    Set<AdhkarKind> adhkar = const {},
  }) {
    final kinds = prayers.length + adhkar.length;
    if (kinds == 0) return const [];
    final days = (maxPending ~/ kinds).clamp(1, maxDays);
    final out = <Reminder>[];
    final seen = <String>{};
    for (var i = 0; i < days + 1 && out.length < maxPending; i++) {
      final schedule = _service.schedule(
        place: place,
        now: now.add(Duration(days: i)),
        method: method,
        hanafiAsr: hanafiAsr,
      );
      final day = schedule.today;
      if (!seen.add(day.date)) continue;
      final dayReminders = <Reminder>[
        for (final p in reminderPrayers)
          if (prayers.contains(p))
            Reminder(
              id: _id(day.date, reminderPrayers.indexOf(p)),
              prayer: p,
              at: day[p].subtract(Duration(minutes: lead)),
              placeName: placeName,
              lead: lead,
            ),
        for (final k in AdhkarKind.values)
          if (adhkar.contains(k))
            Reminder(
              id: _id(day.date, reminderPrayers.length + k.index),
              prayer: k.after,
              at: day[k.after].add(const Duration(minutes: adhkarDelay)),
              placeName: placeName,
              lead: 0,
              adhkar: k,
            ),
      ]..sort((a, b) => a.at.compareTo(b.at));
      for (final r in dayReminders) {
        if (!r.at.isAfter(now)) continue;
        if (out.length >= maxPending) break;
        out.add(r);
      }
    }
    return out;
  }

  /// `YYYYMMDD * 8 + slot`: slots 0 to 5 are the prayers, 6 and 7 the adhkar. Fits in 31 bits
  /// until the year 2700.
  static int _id(String date, int slot) =>
      int.parse(date.replaceAll('-', '')) * 8 + slot;
}
