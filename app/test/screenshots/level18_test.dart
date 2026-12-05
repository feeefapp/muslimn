// Level 18: nearby mosques from the OpenStreetMap pack (docs/plan.md H1).
// Run: flutter test test/screenshots/level18_test.dart   (needs `make app-pack` first)
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslimn/src/features/library/library_home.dart';
import 'package:muslimn/src/features/library/mosques_screen.dart';
import 'package:muslimn/src/ui/kit.dart';

import '../support/harness.dart';

const _algiers =
    '{"id":2507480,"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> scene(
    WidgetTester tester, {
    required String name,
    required Widget home,
    String language = 'en',
    bool dark = false,
    bool place = true,
    Future<void> Function()? after,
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
        if (place) 'place': _algiers,
      },
    );
    await pumpApp(tester, services, home: home);
    if (after != null) await after();
    await shot(tester, name);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('the pack answers near Algiers, nearest first, and is quick', (
    tester,
  ) async {
    usePhone(tester);
    final services = await testServices(tester);
    final watch = Stopwatch()..start();
    final near = services.mosques.nearest(36.7323, 3.0875);
    watch.stop();
    expect(near.length, 20);
    expect(near.first.distanceMeters, lessThan(2000));
    for (var i = 1; i < near.length; i++) {
      expect(
        near[i].distanceMeters,
        greaterThanOrEqualTo(near[i - 1].distanceMeters),
      );
    }
    expect(near.every((m) => m.distanceMeters <= 25000), isTrue);
    expect(watch.elapsedMilliseconds, lessThan(50));
    // Nothing near the middle of the sea; a clear empty list, not an error.
    expect(services.mosques.nearest(38.5, 5.0, maxKm: 5), isEmpty);
  });

  testWidgets('nearby mosques (en)', (tester) async {
    await scene(
      tester,
      name: '68-mosques-en',
      home: const MuslimnStack(label: 'Library', root: MosquesScreen()),
      after: () async {
        expect(find.text('Near Algiers'), findsOneWidget);
        expect(find.textContaining('OpenStreetMap'), findsOneWidget);
      },
    );
  });

  testWidgets('nearby mosques (ar, dark)', (tester) async {
    await scene(
      tester,
      name: '69-mosques-ar-dark',
      language: 'ar',
      dark: true,
      home: const MuslimnStack(label: 'Library', root: MosquesScreen()),
      after: () async {
        expect(find.text('قرب الجزائر'), findsOneWidget);
      },
    );
  });

  testWidgets('without a chosen city it says so', (tester) async {
    await scene(
      tester,
      name: '70-mosques-no-city',
      place: false,
      home: const MuslimnStack(label: 'Library', root: MosquesScreen()),
      after: () async {
        expect(find.textContaining('Choose your city'), findsOneWidget);
      },
    );
  });

  testWidgets('the library lists the mosques row', (tester) async {
    await scene(
      tester,
      name: '71-library-mosques-en',
      home: const MuslimnStack(label: 'Library', root: LibraryHome()),
      after: () async {
        expect(find.text('Mosques near you'), findsOneWidget);
      },
    );
  });
}
