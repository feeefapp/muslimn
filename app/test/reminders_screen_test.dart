// The Reminders screen's notice about exact alarms (Android may hold reminders for an hour
// without them).
import 'package:muslimn/src/features/settings/reminders_screen.dart';
import 'package:muslimn/src/ui/kit.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

const _algiers =
    '{"id":2507480,"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<FakeScheduler> open(
    WidgetTester tester, {
    required bool exact,
    String language = 'en',
  }) async {
    usePhone(tester);
    await loadFonts(tester);
    final scheduler = FakeScheduler()..exact = exact;
    final services = await testServices(
      tester,
      scheduler: scheduler,
      prefs: {
        'language': language,
        'onboarded': true,
        'place': _algiers,
        'remindersOn': true,
      },
    );
    await pumpApp(
      tester,
      services,
      home: const MuslimnStack(label: 'Reminders', root: RemindersScreen()),
    );
    return scheduler;
  }

  testWidgets(
    'without exact alarms the screen explains and offers the settings',
    (tester) async {
      final scheduler = await open(tester, exact: false);
      expect(find.text('Exact timing is off'), findsOneWidget);
      await shot(tester, '17-reminders-exact-off-en-light');

      await tester.tap(find.text('Open settings'));
      await settle(tester);
      expect(scheduler.exactSettingsOpened, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('with exact alarms there is no notice', (tester) async {
    await open(tester, exact: true);
    expect(find.text('Exact timing is off'), findsNothing);
    expect(find.byType(ui.SlideSwitch), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('coming back from Settings with the permission on removes it', (
    tester,
  ) async {
    final scheduler = await open(tester, exact: false);
    expect(find.text('Exact timing is off'), findsOneWidget);

    scheduler.exact = true; // the person allowed it in the system page
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(find.text('Exact timing is off'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
