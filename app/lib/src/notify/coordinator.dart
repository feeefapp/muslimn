import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../data/settings.dart';
import '../ui/format.dart' show prayerNameOf;
import '../ui/theme.dart';
import 'reminder.dart';
import 'scheduler.dart';

/// Keeps the scheduled notifications in step with the settings.
///
/// It reschedules when something that changes the plan changes (reminders on or off, the prayers,
/// the lead, the place, the method, the asr rule, the language) and each time the app comes back to
/// the foreground, which moves the rolling window forward.
class ReminderCoordinator with WidgetsBindingObserver {
  ReminderCoordinator({
    required this._settings,
    required this._planner,
    required this._scheduler,
    required this._now,
    required this._deviceLocale,
  });

  final Settings _settings;
  final ReminderPlanner _planner;
  final ReminderScheduler _scheduler;
  final DateTime Function() _now;
  final Locale Function() _deviceLocale;

  Object? _lastPlan;

  /// Whether this session has scheduled anything that a later "off" must cancel. Nothing is
  /// pending from an earlier session when reminders were left off, so launching with them off
  /// never touches the platform.
  bool _scheduled = false;
  Future<void> _queue = Future.value();

  /// Starts following the settings and the app lifecycle, and schedules once now.
  void start() {
    _settings.addListener(_onSettings);
    WidgetsBinding.instance.addObserver(this);
    unawaited(reschedule());
  }

  void dispose() {
    _settings.removeListener(_onSettings);
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _lastPlan =
          null; // The window moved: plan again even if no setting changed.
      unawaited(reschedule());
    }
  }

  /// Turns reminders on after asking the system for permission. Returns false, leaving them off,
  /// when permission is refused.
  Future<bool> enable() async {
    final granted = await _scheduler.requestPermission();
    await _settings.setRemindersOn(granted);
    return granted;
  }

  Future<void> disable() => _settings.setRemindersOn(false);

  /// See [ReminderScheduler.canScheduleExactly].
  Future<bool> canScheduleExactly() => _scheduler.canScheduleExactly();

  /// See [ReminderScheduler.openExactAlarmSettings].
  Future<void> openExactAlarmSettings() => _scheduler.openExactAlarmSettings();

  void _onSettings() => unawaited(reschedule());

  /// Replaces the pending notifications with a fresh plan, if it differs from the last one.
  /// Calls queue up so two changes in a row never interleave on the platform.
  Future<void> reschedule() => _queue = _queue.then((_) => _run());

  Future<void> _run() async {
    final s = _settings;
    final place = s.place;
    final locale = Locale(s.language ?? _deviceLocale().languageCode);
    final signature = (
      s.remindersOn,
      place?.latitude,
      place?.longitude,
      s.method,
      s.hanafiAsr,
      s.reminderPrayers.map((p) => p.name).join(','),
      s.reminderLead,
      s.reminderAdhkar.map((k) => k.name).join(','),
      locale.languageCode,
      s.arabicIndicDigits,
    );
    if (signature == _lastPlan) return;
    _lastPlan = signature;
    if (!s.remindersOn ||
        place == null ||
        (s.reminderPrayers.isEmpty && s.reminderAdhkar.isEmpty)) {
      if (_scheduled) await _scheduler.cancelAll();
      _scheduled = false;
      return;
    }
    final l10n = lookupL10n(locale);
    final lang = locale.languageCode;
    String digits(String t) =>
        lang == 'ar' && s.arabicIndicDigits ? arabicIndicDigitsOf(t) : t;
    final reminders = _planner.plan(
      place: place,
      now: _now(),
      method: s.method,
      hanafiAsr: s.hanafiAsr,
      prayers: s.reminderPrayers,
      lead: s.reminderLead,
      placeName: place.name(lang),
      adhkar: s.reminderAdhkar,
    );
    _scheduled = true;
    await _scheduler.replaceAll(reminders, (r) {
      final kind = r.adhkar;
      if (kind != null) {
        return ReminderText(
          title: kind == AdhkarKind.morning
              ? l10n.adhkarMorningTitle
              : l10n.adhkarEveningTitle,
          body: l10n.adhkarReminderBody,
        );
      }
      final prayer = prayerNameOf(l10n, r.prayer);
      return ReminderText(
        title: prayer,
        body: digits(
          r.lead == 0
              ? l10n.reminderBodyAt(prayer, r.placeName)
              : l10n.reminderBodyBefore(prayer, r.lead, r.placeName),
        ),
      );
    });
  }
}
