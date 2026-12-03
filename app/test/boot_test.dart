// The splash shown while the services start, and what replaces it.
import 'dart:async';

import 'package:muslimn/src/app/boot.dart';
import 'package:muslimn/src/app/services.dart';
import 'package:muslimn/src/features/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

const _algiers =
    '{"id":2507480,"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'shows the name at once, then the app when the services are ready',
    (tester) async {
      usePhone(tester);
      await loadFonts(tester);
      final ready = Completer<Services>();
      await pumpRoot(tester, MuslimnBoot(start: () => ready.future));
      expect(find.text('مسلمٌ'), findsOneWidget);
      expect(find.byType(MuslimnShell), findsNothing);
      await shot(tester, '19-splash-en-light');

      final services = await testServices(
        tester,
        prefs: {'language': 'en', 'onboarded': true, 'place': _algiers},
      );
      ready.complete(services);
      await settle(tester);
      expect(find.byType(MuslimnShell), findsOneWidget);
      expect(find.text('مسلمٌ'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('says so when the services cannot start', (tester) async {
    usePhone(tester);
    await loadFonts(tester);
    await pumpRoot(
      tester,
      MuslimnBoot(
        start: () => Future.error(StateError('the pack would not open')),
      ),
    );
    expect(find.text('مسلمٌ'), findsOneWidget);
    expect(find.textContaining('the pack would not open'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('uses the device language for the name', (tester) async {
    usePhone(tester);
    await loadFonts(tester);
    tester.platformDispatcher.localeTestValue = const Locale('ar', 'DZ');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    final never = Completer<Services>();
    await pumpRoot(tester, MuslimnBoot(start: () => never.future));
    expect(find.text('مسلمٌ'), findsOneWidget);
    await shot(tester, '19-splash-ar-light');
    await tester.pumpWidget(const SizedBox());
  });
}
