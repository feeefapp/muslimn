// Level 11: Today's sky across a day in Algiers (UTC+1), and the new backdrops.
// Run: flutter test test/screenshots/level11_test.dart
import 'package:muslimn/src/features/prayer/sky.dart';
import 'package:muslimn/src/features/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

const _algiers =
    '{"id":2507480,"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> sky(
    WidgetTester tester, {
    required String name,
    required DateTime utc,
    required String language,
    bool dark = false,
    int tab = 0,
  }) async {
    usePhone(tester);
    tester.platformDispatcher.localeTestValue = const Locale('ar', 'DZ');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await loadFonts(tester);
    final services = await testServices(
      tester,
      now: utc,
      prefs: {
        'language': language,
        'theme': dark ? 'dark' : 'light',
        'onboarded': true,
        'place': _algiers,
      },
    );
    await pumpApp(tester, services, home: MuslimnShell(initialTab: tab));
    await shot(tester, name);
    await tester.pumpWidget(const SizedBox());
  }

  test('the sky follows the prayers', () {
    expect(SkyPhase.values.length, 5);
    expect(SkyPhase.dawn.asset, 'assets/backgrounds/dawn.webp');
  });

  // Algiers is UTC+1 in December: 06:45, 10:00, 15:20, 17:50 and 21:00 local.
  testWidgets('dawn', (t) async {
    await sky(
      t,
      name: '21-sky-dawn-en-light',
      utc: DateTime.utc(2026, 12, 2, 5, 45),
      language: 'en',
    );
  });
  testWidgets('day', (t) async {
    await sky(
      t,
      name: '21-sky-day-fr-light',
      utc: DateTime.utc(2026, 12, 2, 9),
      language: 'fr',
    );
  });
  testWidgets('golden hour, arabic', (t) async {
    await sky(
      t,
      name: '21-sky-golden-ar-light',
      utc: DateTime.utc(2026, 12, 2, 14, 20),
      language: 'ar',
    );
  });
  testWidgets('dusk, dark', (t) async {
    await sky(
      t,
      name: '21-sky-dusk-en-dark',
      utc: DateTime.utc(2026, 12, 2, 16, 50),
      language: 'en',
      dark: true,
    );
  });
  testWidgets('night, dark, arabic', (t) async {
    await sky(
      t,
      name: '21-sky-night-ar-dark',
      utc: DateTime.utc(2026, 12, 2, 20),
      language: 'ar',
      dark: true,
    );
  });
  testWidgets('the wash behind the Quran and Settings tabs', (t) async {
    await sky(
      t,
      name: '21-wash-quran-en-light',
      utc: DateTime.utc(2026, 12, 2, 14, 20),
      language: 'en',
      tab: 1,
    );
  });
  testWidgets('the wash in dark', (t) async {
    await sky(
      t,
      name: '21-wash-settings-en-dark',
      utc: DateTime.utc(2026, 12, 2, 14, 20),
      language: 'en',
      dark: true,
      tab: 3,
    );
  });
}
