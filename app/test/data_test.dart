// The data layer against the real bridge and the real bundled city list: no mocks.
import 'package:muslimn/src/data/models.dart';
import 'package:muslimn/src/data/places.dart';
import 'package:muslimn/src/data/prayer_service.dart';
import 'package:muslimn/src/data/settings.dart';
import 'package:muslimn/src/engine/engine.dart';
import 'package:flutter/services.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('places', () {
    late Places places;
    setUpAll(() async => places = await Places.load(rootBundle));

    test('are found by their English, French and Arabic names', () {
      expect(places.search('algiers').first.id, _algiers.id);
      expect(places.search('Alger').first.id, _algiers.id);
      expect(places.search('الجزائر').first.id, _algiers.id);
    });

    test('nearest to a point in Algiers is Algiers', () {
      expect(places.nearest(36.75, 3.06).id, _algiers.id);
    });

    test('country names follow the language', () {
      expect(places.countryName('DZ', 'ar'), 'الجزائر');
      expect(places.countryName('DZ', 'fr'), 'Algérie');
      expect(places.countryName('ZZ', 'en'), 'ZZ');
    });
  });

  group('settings', () {
    Future<Settings> load(Map<String, Object> values, String? country) async {
      SharedPreferences.setMockInitialValues(values);
      return Settings.load(await SharedPreferences.getInstance(), country);
    }

    test(
      'the Maghreb defaults to 0-9, the rest of the Arabic world to ٠-٩',
      () async {
        expect((await load({}, 'DZ')).arabicIndicDigits, isFalse);
        expect((await load({}, 'MA')).arabicIndicDigits, isFalse);
        expect((await load({}, 'EG')).arabicIndicDigits, isTrue);
        expect((await load({}, null)).arabicIndicDigits, isTrue);
      },
    );

    test('a stored choice beats the regional default', () async {
      expect(
        (await load({'arabicIndicDigits': true}, 'DZ')).arabicIndicDigits,
        isTrue,
      );
    });

    test('the method follows the place until the user picks one', () async {
      final s = await load({}, 'DZ');
      expect(s.method, 'muslim_world_league');
      await s.setPlace(_algiers);
      expect(s.method, 'algeria');
      await s.setMethod('egyptian');
      expect(s.method, 'egyptian');
      await s.setMethod(null);
      expect(s.method, 'algeria');
    });

    test('everything survives a restart', () async {
      final s = await load({}, 'DZ');
      await s.setPlace(_algiers);
      await s.setQuranSize(3);
      await s.toggleBookmark('2:255');
      final prefs = await SharedPreferences.getInstance();
      final again = await Settings.load(prefs, 'DZ');
      expect(again.place?.id, _algiers.id);
      expect(again.quranSize, 3);
      expect(again.bookmarks, contains('2:255'));
    });
  });

  group('prayer times', () {
    late PrayerService service;
    setUpAll(() {
      tz_data.initializeTimeZones();
      service = PrayerService(FfiEngine.open());
    });

    PrayerSchedule schedule(
      DateTime now, {
      Place place = _algiers,
      String method = 'algeria',
    }) => service.schedule(
      place: place,
      now: now,
      method: method,
      hanafiAsr: false,
    );

    test('Algiers on 2 December 2026, in local time', () {
      final day = schedule(DateTime.utc(2026, 12, 2, 14, 20)).today;
      String hm(Prayer p) =>
          '${day[p].hour.toString().padLeft(2, '0')}:${day[p].minute.toString().padLeft(2, '0')}';
      // Pinned from the engine, which the Rust conformance suite checks against reference tables.
      expect(hm(Prayer.fajr), '06:11');
      expect(hm(Prayer.dhuhr), '12:37');
      expect(hm(Prayer.asr), '15:13');
      expect(hm(Prayer.maghrib), '17:32');
      expect(hm(Prayer.isha), '18:58');
    });

    test(
      'the next prayer is Maghrib at 15:20 and tomorrow\'s Fajr after Isha',
      () {
        expect(
          schedule(DateTime.utc(2026, 12, 2, 14, 20))
              .next(DateTime.utc(2026, 12, 2, 14, 20))
              .prayer,
          Prayer.maghrib,
        );
        final late = DateTime.utc(2026, 12, 2, 20, 30);
        final next = schedule(late).next(late);
        expect(next.prayer, Prayer.fajr);
        expect(next.tomorrow, isTrue);
      },
    );

    test('the night markers fall between Isha and the next Fajr', () {
      final s = schedule(DateTime.utc(2026, 12, 2, 14, 20));
      expect(s.middleOfNight.isAfter(s.today[Prayer.isha]), isTrue);
      expect(s.lastThirdOfNight.isAfter(s.middleOfNight), isTrue);
      expect(s.lastThirdOfNight.isBefore(s.tomorrow[Prayer.fajr]), isTrue);
    });

    test('the Hanafi Asr is later than the standard one', () {
      final now = DateTime.utc(2026, 12, 2, 14, 20);
      final hanafi = service.schedule(
        place: _algiers,
        now: now,
        method: 'algeria',
        hanafiAsr: true,
      );
      expect(
        hanafi.today[Prayer.asr].isAfter(schedule(now).today[Prayer.asr]),
        isTrue,
      );
    });

    test('the polar night is reported, not guessed', () {
      const tromso = Place(
        id: 1,
        en: 'Tromsø',
        fr: 'Tromsø',
        ar: 'ترومسو',
        latitude: 69.65,
        longitude: 18.96,
        country: 'NO',
        timezone: 'Europe/Oslo',
        population: 70000,
      );
      expect(
        () => schedule(
          DateTime.utc(2026, 6, 21, 12),
          place: tromso,
          method: 'muslim_world_league',
        ),
        throwsA(isA<EngineException>().having((e) => e.code, 'code', 'polar')),
      );
    });

    test('the qibla from Algiers is about 105 degrees from true north', () {
      final q = service.qibla(_algiers, DateTime.utc(2026, 12, 2));
      expect(q.bearing, closeTo(105.4, 0.2));
      expect(q.distanceKm, closeTo(3923, 30));
    });
  });
}
