// Prayer reminders against the real bridge: the plan, and the coordinator that keeps the
// platform's pending notifications in step with the settings. Only the platform is faked.
import 'package:muslimn/src/data/models.dart';
import 'package:muslimn/src/data/prayer_service.dart';
import 'package:muslimn/src/data/settings.dart';
import 'package:muslimn/src/engine/engine.dart';
import 'package:muslimn/src/notify/coordinator.dart';
import 'package:muslimn/src/notify/reminder.dart';
import 'package:muslimn/src/notify/scheduler.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;

const _algiers = Place(
  id: 2507480,
  en: 'Algiers',
  fr: 'Alger',
  ar: 'الجزائر',
  latitude: 36.7323,
  longitude: 3.0875,
  country: 'DZ',
  timezone: 'Africa/Algiers',
  population: 2364230,
);

const _oran = Place(
  id: 2485926,
  en: 'Oran',
  fr: 'Oran',
  ar: 'وهران',
  latitude: 35.6911,
  longitude: -0.6417,
  country: 'DZ',
  timezone: 'Africa/Algiers',
  population: 645984,
);

/// 15:20 in Algiers on 2 December 2026: Asr (15:13) has started, Maghrib (17:32) has not.
final _now = DateTime.utc(2026, 12, 2, 14, 20);

class _FakeScheduler implements ReminderScheduler {
  _FakeScheduler({this.grant = true});

  bool grant;
  int cancels = 0;
  int replaces = 0;
  List<Reminder> pending = [];
  List<ReminderText> texts = [];

  @override
  Future<bool> requestPermission() async => grant;

  @override
  Future<void> replaceAll(
    List<Reminder> reminders,
    ReminderText Function(Reminder) text,
  ) async {
    replaces++;
    pending = reminders;
    texts = [for (final r in reminders) text(r)];
  }

  @override
  Future<bool> canScheduleExactly() async => true;

  @override
  Future<void> openExactAlarmSettings() async {}

  @override
  Future<void> cancelAll() async {
    cancels++;
    pending = [];
    texts = [];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrayerService service;
  late ReminderPlanner planner;

  setUpAll(() {
    tz_data.initializeTimeZones();
    service = PrayerService(FfiEngine.open());
    planner = ReminderPlanner(service);
  });

  List<Reminder> plan({
    Set<Prayer> prayers = defaultReminderPrayers,
    int lead = 0,
    Place place = _algiers,
    Set<AdhkarKind> adhkar = const {},
  }) => planner.plan(
    place: place,
    now: _now,
    method: 'algeria',
    hanafiAsr: false,
    prayers: prayers,
    lead: lead,
    placeName: place.en,
    adhkar: adhkar,
  );

  group('the plan', () {
    test('starts at the next prayer and never reminds about the past', () {
      final r = plan();
      expect(r.first.prayer, Prayer.maghrib);
      expect(r.every((x) => x.at.isAfter(_now)), isTrue);
      expect(
        [for (var i = 1; i < r.length; i++) r[i].at.isAfter(r[i - 1].at)]
            .every((ok) => ok),
        isTrue,
        reason: 'in time order',
      );
    });

    test(
      'five prayers fit iOS\'s 64 pending notifications with room to spare',
      () {
        final r = plan();
        expect(r.length, lessThanOrEqualTo(60));
        expect(r.length, greaterThan(50));
        expect(
          {for (final x in r) x.id}.length,
          r.length,
          reason: 'ids are unique',
        );
      },
    );

    test('the window shrinks as more prayers are enabled', () {
      final five = plan();
      final six = plan(prayers: {...defaultReminderPrayers, Prayer.sunrise});
      expect(six.length, lessThanOrEqualTo(60));
      expect(six.last.at.isBefore(five.last.at), isTrue);
    });

    test(
      'a lead moves every reminder earlier by exactly that many minutes',
      () {
        final at = plan();
        final before = plan(lead: 15);
        // Same prayers, so compare the first one they share.
        expect(before.first.prayer, Prayer.maghrib);
        expect(
          at.first.at.difference(before.first.at),
          const Duration(minutes: 15),
        );
      },
    );

    test(
      'with a lead, a prayer that is already inside the lead is skipped',
      () {
        // 15:20 now; Maghrib 17:32 with a 3 h lead is 14:32, already past.
        final r = plan(lead: 30, prayers: {Prayer.maghrib});
        expect(r.first.at.isAfter(_now), isTrue);
      },
    );

    test('no prayers, no reminders', () {
      expect(plan(prayers: {}), isEmpty);
    });

    test('ids are stable for the same day and prayer', () {
      expect(plan().map((r) => r.id), plan().map((r) => r.id));
    });
  });

  group('adhkar reminders', () {
    test('morning follows Fajr and evening follows Asr by fifteen minutes', () {
      // From 01:00 UTC (02:00 in Algiers) every one of today's times is still ahead.
      Reminder first(Set<Prayer> prayers, Set<AdhkarKind> adhkar) => planner
          .plan(
            place: _algiers,
            now: DateTime.utc(2026, 12, 2, 1),
            method: 'algeria',
            hanafiAsr: false,
            prayers: prayers,
            lead: 0,
            placeName: 'Algiers',
            adhkar: adhkar,
          )
          .first;
      final fajr = first({Prayer.fajr}, {});
      final asr = first({Prayer.asr}, {});
      final morning = first({}, {AdhkarKind.morning});
      final evening = first({}, {AdhkarKind.evening});
      expect(morning.adhkar, AdhkarKind.morning);
      expect(morning.prayer, Prayer.fajr);
      expect(morning.at.difference(fajr.at), const Duration(minutes: 15));
      expect(evening.adhkar, AdhkarKind.evening);
      expect(evening.at.difference(asr.at), const Duration(minutes: 15));
    });

    test(
      'they ignore the prayer lead, share the window and keep ids unique',
      () {
        final r = plan(lead: 30, adhkar: AdhkarKind.values.toSet());
        final morning = r.firstWhere((x) => x.adhkar == AdhkarKind.morning);
        final fajr = r.firstWhere(
          (x) => x.adhkar == null && x.prayer == Prayer.fajr,
        );
        // Fajr is announced 30 minutes early; the adhkar come 15 minutes after it, so 45 later.
        expect(morning.at.difference(fajr.at), const Duration(minutes: 45));
        expect(r.length, lessThanOrEqualTo(60));
        expect({for (final x in r) x.id}.length, r.length);
        expect(
          r.map((x) => x.at).toList()..sort(),
          r.map((x) => x.at).toList(),
        );
      },
    );

    test('nothing in the past', () {
      // Asr (15:13) has passed, its adhkar (15:28) have not: 15:20 now.
      final r = plan(prayers: {}, adhkar: {AdhkarKind.evening});
      expect(r.first.at.isAfter(_now), isTrue);
      expect(r.first.at.day, 2);
    });
  });

  group('the coordinator', () {
    late Settings settings;
    late _FakeScheduler scheduler;
    late ReminderCoordinator coordinator;

    Future<void> build({
      Map<String, Object> prefs = const {},
      String device = 'en',
      bool grant = true,
    }) async {
      SharedPreferences.setMockInitialValues({
        'place':
            '{"id":${_algiers.id},"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}',
        ...prefs,
      });
      settings = await Settings.load(
        await SharedPreferences.getInstance(),
        'DZ',
      );
      scheduler = _FakeScheduler(grant: grant);
      coordinator = ReminderCoordinator(
        settings: settings,
        planner: planner,
        scheduler: scheduler,
        now: () => _now,
        deviceLocale: () => Locale(device),
      )..start();
      addTearDown(coordinator.dispose);
      await coordinator.reschedule();
    }

    test('reminders start off, and nothing is scheduled', () async {
      await build();
      expect(settings.remindersOn, isFalse);
      expect(scheduler.pending, isEmpty);
      expect(scheduler.replaces, 0);
    });

    test('turning them on asks permission, then schedules in the person\'s language', () async {
      await build();
      expect(await coordinator.enable(), isTrue);
      await coordinator.reschedule();
      expect(settings.remindersOn, isTrue);
      expect(scheduler.pending.first.prayer, Prayer.maghrib);
      expect(scheduler.texts.first.title, 'Maghrib');
      expect(scheduler.texts.first.body, 'It is time for Maghrib in Algiers.');
    });

    test('a refused permission leaves them off', () async {
      await build(grant: false);
      expect(await coordinator.enable(), isFalse);
      expect(settings.remindersOn, isFalse);
      expect(scheduler.pending, isEmpty);
    });

    test(
      'the text follows the app language, and Arabic digits follow the setting',
      () async {
        await build(
          prefs: {
            'remindersOn': true,
            'reminderLead': 10,
            'language': 'ar',
            'arabicIndicDigits': true,
          },
        );
        expect(scheduler.texts.first.title, 'المغرب');
        expect(scheduler.texts.first.body, 'المغرب بعد ١٠ دقيقة · الجزائر');
      },
    );

    test('with no language chosen it follows the device', () async {
      await build(prefs: {'remindersOn': true}, device: 'fr');
      expect(scheduler.texts.first.body, 'C’est l’heure de Maghrib à Alger.');
    });

    test('changing the place, the lead or the prayers reschedules', () async {
      await build(prefs: {'remindersOn': true});
      final before = scheduler.replaces;
      await settings.setPlace(_oran);
      await coordinator.reschedule();
      expect(scheduler.replaces, before + 1);
      expect(scheduler.pending.first.placeName, 'Oran');

      await settings.setReminderLead(15);
      await coordinator.reschedule();
      expect(scheduler.replaces, before + 2);

      await settings.setReminderPrayer(Prayer.fajr, on: false);
      await coordinator.reschedule();
      expect(scheduler.replaces, before + 3);
      expect(scheduler.pending.any((r) => r.prayer == Prayer.fajr), isFalse);
    });

    test('an unrelated setting does not touch the notifications', () async {
      await build(prefs: {'remindersOn': true});
      final before = scheduler.replaces;
      await settings.toggleBookmark('2:255');
      await settings.setQuranSize(2);
      await coordinator.reschedule();
      expect(scheduler.replaces, before);
    });

    test('turning them off cancels everything pending', () async {
      await build(prefs: {'remindersOn': true});
      expect(scheduler.pending, isNotEmpty);
      await coordinator.disable();
      await coordinator.reschedule();
      expect(scheduler.pending, isEmpty);
      expect(scheduler.cancels, greaterThan(0));
    });

    test('adhkar alone schedule, with their own words', () async {
      await build(
        prefs: {
          'remindersOn': true,
          'reminderPrayers': <String>[],
          'reminderAdhkar': ['morning'],
        },
      );
      expect(scheduler.pending, isNotEmpty);
      expect(
        scheduler.pending.every((r) => r.adhkar == AdhkarKind.morning),
        isTrue,
      );
      expect(scheduler.texts.first.title, 'Morning adhkar');
      await settings.setReminderAdhkar(AdhkarKind.evening, on: true);
      await coordinator.reschedule();
      expect(scheduler.texts.map((t) => t.title).toSet(), {
        'Morning adhkar',
        'Evening adhkar',
      });
      await settings.setReminderAdhkar(AdhkarKind.morning, on: false);
      await settings.setReminderAdhkar(AdhkarKind.evening, on: false);
      await coordinator.reschedule();
      expect(scheduler.pending, isEmpty);
    });

    test('adhkar choices survive a restart', () async {
      await build(prefs: {'remindersOn': true});
      await settings.setReminderAdhkar(AdhkarKind.evening, on: true);
      final reloaded = await Settings.load(
        await SharedPreferences.getInstance(),
        'DZ',
      );
      expect(reloaded.reminderAdhkar, {AdhkarKind.evening});
    });

    test('settings survive a restart', () async {
      await build(prefs: {'remindersOn': true, 'reminderLead': 5});
      await settings.setReminderPrayer(Prayer.sunrise, on: true);
      final reloaded = await Settings.load(
        await SharedPreferences.getInstance(),
        'DZ',
      );
      expect(reloaded.remindersOn, isTrue);
      expect(reloaded.reminderLead, 5);
      expect(reloaded.reminderPrayers, contains(Prayer.sunrise));
    });
  });
}
