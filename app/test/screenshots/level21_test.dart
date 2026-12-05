// Level 21: the Quran by mushaf page (docs/plan.md H3).
// Run: flutter test test/screenshots/level21_test.dart   (needs `make app-pack` first)
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslimn/src/features/quran/mushaf_screen.dart';
import 'package:muslimn/src/features/quran/quran_home.dart';
import 'package:muslimn/src/ui/kit.dart';

import '../support/harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> scene(
    WidgetTester tester, {
    required String name,
    required Widget home,
    String language = 'en',
    bool dark = false,
    bool tajweed = false,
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
        'tajweed': tajweed,
      },
    );
    await pumpApp(tester, services, home: home);
    await tester.pump(const Duration(milliseconds: 300));
    if (after != null) await after();
    await shot(tester, name);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('the 604 pages cover every ayah once, in order', (tester) async {
    usePhone(tester);
    final services = await testServices(tester);
    var total = 0;
    var last = 0;
    for (var p = 1; p <= 604; p++) {
      final ayat = services.quran.page(p);
      expect(ayat, isNotEmpty, reason: 'page $p');
      for (final a in ayat) {
        expect(a.page, p);
        expect(a.ordinal, greaterThan(last));
        last = a.ordinal;
        total++;
      }
    }
    expect(total, 6236);
  });

  testWidgets('page 1 is al-Fatiha, with its name and seven ayat', (
    tester,
  ) async {
    await scene(
      tester,
      name: '79-mushaf-page-1-en',
      home: const MuslimnStack(label: 'Quran', root: MushafScreen(page: 1)),
      after: () async {
        expect(find.text('الفاتحة'), findsOneWidget);
        expect(find.text('Page 1'), findsOneWidget);
        expect(find.text('Next page'), findsOneWidget);
      },
    );
  });

  testWidgets('turning the page goes to al-Baqara (tajweed, dark)', (
    tester,
  ) async {
    await scene(
      tester,
      name: '80-mushaf-page-2-tajweed-dark',
      dark: true,
      tajweed: true,
      home: const MuslimnStack(label: 'Quran', root: MushafScreen(page: 1)),
      after: () async {
        await tester.tap(find.text('Next page'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Page 2'), findsOneWidget);
        expect(find.text('البقرة'), findsWidgets);
      },
    );
  });

  testWidgets('a swipe to the right turns to the next page', (tester) async {
    await scene(
      tester,
      name: '81-mushaf-swiped',
      home: const MuslimnStack(label: 'Quran', root: MushafScreen(page: 10)),
      after: () async {
        await tester.fling(find.text('Page 10'), const Offset(300, 0), 1200);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Page 11'), findsOneWidget);
      },
    );
  });

  testWidgets('the Quran tab offers the pages', (tester) async {
    await scene(
      tester,
      name: '82-quran-home-pages',
      home: const MuslimnStack(label: 'Quran', root: QuranHome()),
      after: () async {
        expect(find.text('Mushaf pages'), findsOneWidget);
      },
    );
  });
}
