// Level 5: settings and About, with the real pack's attributions.
// Run: flutter test test/screenshots/level5_test.dart
import 'package:muslimn/src/features/settings/about_screen.dart';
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
    required Widget home,
    bool dark = false,
    bool signedIn = false,
    double height = 844,
    Future<void> Function()? act,
    Map<String, Object> extra = const {},
  }) async {
    usePhone(tester, height: height);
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
        if (signedIn)
          'profile': '{"name":"Amina Benali","email":"amina@example.com"}',
        ...extra,
      },
    );
    await pumpApp(tester, services, home: home);
    await act?.call();
    await shot(tester, name);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('settings, arabic, light', (tester) async {
    await screen(
      tester,
      name: '12-settings-ar-light',
      language: 'ar',
      home: const MuslimnShell(initialTab: 4),
    );
  });
  testWidgets('settings, english, dark, signed in', (tester) async {
    await screen(
      tester,
      name: '12-settings-en-dark',
      language: 'en',
      dark: true,
      signedIn: true,
      home: const MuslimnShell(initialTab: 4),
    );
  });
  testWidgets('settings, french, light, whole page', (tester) async {
    await screen(
      tester,
      name: '12-settings-fr-light-full',
      language: 'fr',
      height: 1500,
      home: const MuslimnShell(initialTab: 4),
    );
  });
  testWidgets('language sheet, arabic, light', (tester) async {
    await screen(
      tester,
      name: '13-language-sheet-ar-light',
      language: 'ar',
      home: const MuslimnShell(initialTab: 4),
      act: () async {
        await tester.tap(find.text('اللغة'));
        await settle(tester);
      },
    );
  });
  testWidgets('about, arabic, light', (tester) async {
    await screen(
      tester,
      name: '14-about-ar-light',
      language: 'ar',
      home: const AboutScreen(),
    );
  });
  testWidgets('about, english, dark, whole page', (tester) async {
    await screen(
      tester,
      name: '14-about-en-dark-full',
      language: 'en',
      dark: true,
      height: 2000,
      home: const AboutScreen(),
    );
  });
}
