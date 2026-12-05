// Level 22: adhkar reminders on the Reminders screen (docs/plan.md F3b).
// Run: flutter test test/screenshots/level22_test.dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslimn/src/features/settings/reminders_screen.dart';
import 'package:muslimn/src/notify/reminder.dart';
import 'package:muslimn/src/ui/kit.dart';

import '../support/harness.dart';

const _algiers =
    '{"id":2507480,"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> scene(
    WidgetTester tester, {
    required String name,
    String language = 'en',
    bool dark = false,
    Future<void> Function(dynamic services)? after,
  }) async {
    usePhone(tester);
    tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await loadFonts(tester);
    final services = await testServices(
      tester,
      prefs: {
        'language': language,
        'theme': dark ? 'dark' : 'light',
        'onboarded': true,
        'place': _algiers,
        'remindersOn': true,
        'reminderAdhkar': ['morning'],
      },
    );
    await pumpApp(
      tester,
      services,
      home: const MuslimnStack(label: 'Settings', root: RemindersScreen()),
    );
    await tester.pump(const Duration(milliseconds: 300));
    if (after != null) await after(services);
    await shot(tester, name);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('the reminders screen offers morning and evening adhkar (en)', (
    tester,
  ) async {
    await scene(
      tester,
      name: '83-reminders-adhkar-en',
      after: (services) async {
        expect(find.text('Morning adhkar'), findsOneWidget);
        expect(find.text('Evening adhkar'), findsOneWidget);
        expect(services.settings.reminderAdhkar, {AdhkarKind.morning});
      },
    );
  });

  testWidgets('the adhkar switches follow the settings (ar, dark)', (
    tester,
  ) async {
    await scene(
      tester,
      name: '84-reminders-adhkar-ar-dark',
      language: 'ar',
      dark: true,
      after: (services) async {
        expect(find.text('أذكار الصباح'), findsOneWidget);
        expect(find.text('أذكار المساء'), findsOneWidget);
      },
    );
  });
}
