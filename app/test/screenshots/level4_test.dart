// Level 4: prayer times and qibla for Algiers at 15:20, pinned by the harness.
// Run: flutter test test/screenshots/level4_test.dart
import 'package:muslimn/src/features/qibla/qibla_screen.dart';
import 'package:muslimn/src/features/settings/prayer_settings_screen.dart';
import 'package:muslimn/src/features/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

const _algiers =
    '{"id":2507480,"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> screen(
    WidgetTester tester, {
    required String name,
    required String language,
    required Widget Function(double magnetic) home,
    bool dark = false,
    Map<String, Object> extra = const {},
  }) async {
    usePhone(tester);
    tester.platformDispatcher.localeTestValue = const Locale('ar', 'DZ');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await loadFonts(tester);
    final services = await testServices(
      tester,
      prefs: {
        'language': language,
        'theme': dark ? 'dark' : 'light',
        'onboarded': true,
        'place': _algiers,
        ...extra,
      },
    );
    final magnetic = services.prayer
        .qibla(services.settings.place!, services.now())
        .magneticBearing;
    await pumpApp(tester, services, home: home(magnetic));
    await shot(tester, name);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('today, arabic, light', (tester) async {
    await screen(
      tester,
      name: '09-today-ar-light',
      language: 'ar',
      home: (_) => const MuslimnShell(),
    );
  });
  testWidgets('today, french, dark', (tester) async {
    await screen(
      tester,
      name: '09-today-fr-dark',
      language: 'fr',
      dark: true,
      home: (_) => const MuslimnShell(),
    );
  });
  testWidgets('today, english, light, 24-hour', (tester) async {
    await screen(
      tester,
      name: '09-today-en-light',
      language: 'en',
      extra: {'use24h': false},
      home: (_) => const MuslimnShell(),
    );
  });
  testWidgets('qibla, no sensor, arabic, light', (tester) async {
    await screen(
      tester,
      name: '10-qibla-ar-light',
      language: 'ar',
      home: (_) => const MuslimnShell(initialTab: 2),
    );
  });
  testWidgets('qibla, turning, english, dark', (tester) async {
    await screen(
      tester,
      name: '10-qibla-turning-en-dark',
      language: 'en',
      dark: true,
      home: (_) => const QiblaScreen(heading: 40),
    );
  });
  testWidgets('qibla, aligned, arabic, light', (tester) async {
    await screen(
      tester,
      name: '10-qibla-aligned-ar-light',
      language: 'ar',
      home: (magnetic) => QiblaScreen(heading: magnetic + 1),
    );
  });
  testWidgets('prayer settings, arabic, light', (tester) async {
    await screen(
      tester,
      name: '11-prayer-settings-ar-light',
      language: 'ar',
      home: (_) => const PrayerSettingsScreen(),
    );
  });
  testWidgets('prayer settings, french, dark', (tester) async {
    await screen(
      tester,
      name: '11-prayer-settings-fr-dark',
      language: 'fr',
      dark: true,
      extra: {'method': 'muslim_world_league', 'hanafiAsr': true},
      home: (_) => const PrayerSettingsScreen(),
    );
  });
}
