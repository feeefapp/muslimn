// Level 7: prayer reminders, off, on, and the permission refused.
// Run: flutter test test/screenshots/level7_test.dart
import 'package:muslimn/src/features/settings/reminders_screen.dart';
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

  Future<FakeScheduler> remindersScreen(
    WidgetTester tester, {
    required String name,
    required String language,
    bool dark = false,
    Map<String, Object> extra = const {},
    bool grant = true,
    Future<void> Function()? act,
    Widget? home,
  }) async {
    usePhone(tester);
    tester.platformDispatcher.localeTestValue = const Locale('ar', 'DZ');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await loadFonts(tester);
    final scheduler = FakeScheduler(grant: grant);
    final services = await testServices(
      tester,
      scheduler: scheduler,
      prefs: {
        'language': language,
        'theme': dark ? 'dark' : 'light',
        'onboarded': true,
        'place': _algiers,
        ...extra,
      },
    );
    await pumpApp(
      tester,
      services,
      home:
          home ?? const MuslimnStack(label: 'Reminders', root: RemindersScreen()),
    );
    await act?.call();
    await shot(tester, name);
    await tester.pumpWidget(const SizedBox());
    return scheduler;
  }

  testWidgets('reminders off, arabic, light', (tester) async {
    final scheduler = await remindersScreen(
      tester,
      name: '17-reminders-off-ar-light',
      language: 'ar',
    );
    expect(scheduler.pending, isEmpty);
  });

  testWidgets('turning reminders on schedules and shows the choices', (
    tester,
  ) async {
    final scheduler = await remindersScreen(
      tester,
      name: '17-reminders-on-en-dark',
      language: 'en',
      dark: true,
      act: () async {
        await tester.tap(find.byType(ui.SlideSwitch).first);
        await settle(tester);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await settle(tester);
      },
    );
    expect(scheduler.pending, isNotEmpty);
    expect(
      find.text('At prayer time'),
      findsNothing,
    ); // the tree is gone after the shot
  });

  testWidgets('a refused permission shows the notice and schedules nothing', (
    tester,
  ) async {
    final scheduler = await remindersScreen(
      tester,
      name: '17-reminders-denied-fr-light',
      language: 'fr',
      grant: false,
      act: () async {
        await tester.tap(find.byType(ui.SlideSwitch).first);
        await settle(tester);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await settle(tester);
      },
    );
    expect(scheduler.pending, isEmpty);
  });

  testWidgets('already on, with a lead and sunrise, in the settings tab', (
    tester,
  ) async {
    await remindersScreen(
      tester,
      name: '17-settings-reminders-row-en-light',
      language: 'en',
      extra: {'remindersOn': true, 'reminderLead': 15},
      home: const MuslimnShell(initialTab: 4),
    );
  });

  testWidgets('on with a lead, arabic, light', (tester) async {
    await remindersScreen(
      tester,
      name: '17-reminders-lead-ar-light',
      language: 'ar',
      extra: {'remindersOn': true, 'reminderLead': 10},
    );
  });
}
