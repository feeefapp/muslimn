// Level 8: the Hijri date on Today, and its shift in the prayer settings.
// Run: flutter test test/screenshots/level8_test.dart
import 'package:muslimn/src/features/settings/prayer_settings_screen.dart';
import 'package:muslimn/src/features/shell/shell.dart';
import 'package:muslimn/src/ui/kit.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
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
    required Widget home,
    bool dark = false,
    Map<String, Object> extra = const {},
    Future<void> Function()? act,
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
    await pumpApp(tester, services, home: home);
    await act?.call();
    await shot(tester, name);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('today with the Hijri date, arabic, light', (tester) async {
    await screen(
      tester,
      name: '18-today-hijri-ar-light',
      language: 'ar',
      home: const MuslimnShell(),
    );
  });

  testWidgets('today with the Hijri date, french, dark', (tester) async {
    await screen(
      tester,
      name: '18-today-hijri-fr-dark',
      language: 'fr',
      dark: true,
      home: const MuslimnShell(),
    );
  });

  testWidgets('the shift control, english, light, shifted by one day', (
    tester,
  ) async {
    await screen(
      tester,
      name: '18-hijri-shift-en-light',
      language: 'en',
      extra: {'hijriAdjust': 1},
      home: const MuslimnStack(label: 'Prayer', root: PrayerSettingsScreen()),
      act: () async {
        await tester.ensureVisible(find.byType(ui.SegmentedControl<int>));
        await settle(tester);
      },
    );
  });
}
