// The Hijri date against the real bridge: the service, the saved shift, and the line on Today.
import 'package:muslimn/src/data/models.dart';
import 'package:muslimn/src/data/prayer_service.dart';
import 'package:muslimn/src/data/settings.dart';
import 'package:muslimn/src/engine/engine.dart';
import 'package:muslimn/src/features/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';

const _algiers =
    '{"id":2507480,"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the service', () {
    late PrayerService service;
    setUpAll(() => service = PrayerService(FfiEngine.open()));

    test('2 December 2026 is 21 Jumada al-thani 1448 by the civil rule', () {
      expect(
        service.hijri('2026-12-02'),
        const HijriDate(year: 1448, month: 6, day: 21),
      );
    });

    test('a shift moves the date by whole days, across a month end', () {
      expect(
        service.hijri('2026-12-02', adjust: 1),
        const HijriDate(year: 1448, month: 6, day: 22),
      );
      expect(
        service.hijri('2026-12-02', adjust: -2),
        const HijriDate(year: 1448, month: 6, day: 19),
      );
      // 1 Ramadan 1447 (2026-02-18 by the rule) minus a day is the last of Sha'ban.
      final first = service.hijri('2026-02-18');
      expect(first.month, 9);
      expect(first.day, 1);
      final before = service.hijri('2026-02-18', adjust: -1);
      expect(before.month, 8);
    });

    test('a shift outside two days is refused by the core', () {
      expect(
        () => service.hijri('2026-12-02', adjust: 3),
        throwsA(isA<EngineException>()),
      );
    });
  });

  group('the setting', () {
    test(
      'is saved, clamped to two days either way, and survives a restart',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final settings = await Settings.load(prefs, 'DZ');
        expect(settings.hijriAdjust, 0);
        await settings.setHijriAdjust(-1);
        expect(settings.hijriAdjust, -1);
        await settings.setHijriAdjust(9);
        expect(settings.hijriAdjust, 2);
        expect((await Settings.load(prefs, 'DZ')).hijriAdjust, 2);
      },
    );

    test('a damaged stored value is clamped, not trusted', () async {
      SharedPreferences.setMockInitialValues({'hijriAdjust': 40});
      final settings = await Settings.load(
        await SharedPreferences.getInstance(),
        'DZ',
      );
      expect(settings.hijriAdjust, 2);
    });
  });

  group('on Today', () {
    Future<void> open(
      WidgetTester tester,
      String language, {
      Map<String, Object> extra = const {},
    }) async {
      usePhone(tester);
      await loadFonts(tester);
      final services = await testServices(
        tester,
        prefs: {
          'language': language,
          'onboarded': true,
          'place': _algiers,
          'arabicIndicDigits': false,
          ...extra,
        },
      );
      await pumpApp(tester, services, home: const MuslimnShell());
    }

    testWidgets('English shows the date under the Gregorian one', (
      tester,
    ) async {
      await open(tester, 'en');
      expect(find.text('21 Jumada al-thani 1448 AH'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('French uses its own month name and suffix', (tester) async {
      await open(tester, 'fr');
      expect(find.text('21 joumada ath-thania 1448 H'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Arabic uses its own month name and suffix', (tester) async {
      await open(tester, 'ar');
      expect(find.text('21 جمادى الآخرة 1448 هـ'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the saved shift changes the day shown', (tester) async {
      await open(tester, 'en', extra: {'hijriAdjust': 1});
      expect(find.textContaining('22 Jumada al-thani 1448'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
