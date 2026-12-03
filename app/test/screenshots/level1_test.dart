// Level 1: first launch. Real app code, real bridge and base pack; renders PNGs into
// docs/screenshots. Run: flutter test test/screenshots/level1_test.dart
import 'package:muslimn/src/features/onboarding/onboarding.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> onboarding(
    WidgetTester tester, {
    required String language,
    required String name,
    int step = 0,
    bool dark = false,
    bool pickPlace = false,
    bool signedIn = false,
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
        if (pickPlace || step >= 2) 'place': '{"id":2507480,"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}',
        if (signedIn)
          'profile': '{"name":"Amina Benali","email":"amina@example.com"}',
      },
    );
    await pumpApp(tester, services, home: OnboardingFlow(initialStep: step));
    await shot(tester, name);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('welcome, arabic, light', (tester) async {
    await onboarding(tester, language: 'ar', name: '01-welcome-ar-light');
  });
  testWidgets('welcome, french, dark', (tester) async {
    await onboarding(
      tester,
      language: 'fr',
      name: '01-welcome-fr-dark',
      dark: true,
    );
  });
  testWidgets('place, arabic, light', (tester) async {
    await onboarding(
      tester,
      language: 'ar',
      name: '02-place-ar-light',
      step: 1,
      pickPlace: true,
    );
  });
  testWidgets('place, english, dark', (tester) async {
    await onboarding(
      tester,
      language: 'en',
      name: '02-place-en-dark',
      step: 1,
      dark: true,
    );
  });
  testWidgets('account, arabic, light', (tester) async {
    await onboarding(
      tester,
      language: 'ar',
      name: '03-account-ar-light',
      step: 2,
    );
  });
  testWidgets('account signed in, english, light', (tester) async {
    await onboarding(
      tester,
      language: 'en',
      name: '03-account-signed-in-en-light',
      step: 2,
      signedIn: true,
    );
  });
  testWidgets('ready, arabic, light', (tester) async {
    await onboarding(
      tester,
      language: 'ar',
      name: '04-ready-ar-light',
      step: 3,
    );
  });
}
