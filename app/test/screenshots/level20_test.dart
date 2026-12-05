// Level 20: tajweed colours in the reader (docs/plan.md H3).
// Run: flutter test test/screenshots/level20_test.dart   (needs `make app-pack` first)
import 'package:flutter/widgets.dart';
import 'package:muslimn_design/muslimn_design.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslimn/src/data/tajweed_repository.dart';
import 'package:muslimn/src/features/quran/reader_screen.dart';

import '../support/harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> scene(
    WidgetTester tester, {
    required String name,
    required Widget home,
    String language = 'en',
    bool dark = false,
    bool tajweed = true,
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

  testWidgets('every mark sits on letters its rule needs', (tester) async {
    usePhone(tester);
    final services = await testServices(tester);
    expect(services.tajweed.available, isTrue);
    var total = 0;
    var wrong = 0;
    final seen = <TajweedGroup>{};
    for (var s = 1; s <= 114; s++) {
      for (final a in services.quran.ayat(s)) {
        for (final m in services.tajweed.marks(s, a.number)) {
          total++;
          seen.add(m.group);
          expect(
            m.end,
            lessThanOrEqualTo(a.text.length),
            reason: '$s:${a.number}',
          );
          expect(m.start, lessThan(m.end));
          final seg = a.text.substring(m.start, m.end);
          final ok = switch (m.group) {
            TajweedGroup.qalqalah => RegExp('[قطبجد]').hasMatch(seg),
            TajweedGroup.silent => seg.trim().isNotEmpty,
            _ => true,
          };
          if (!ok) wrong++;
        }
      }
    }
    expect(seen, TajweedGroup.values.toSet());
    expect(total, 60057);
    // Qalqalah is the one rule a letter check settles: it must be all but exact.
    expect(wrong, 0);
    // Al-Fatiha, first ayah: the lam of "Allah" is a hamzat-wasl/lam-shamsiyya region, so marks exist.
    expect(services.tajweed.marks(1, 1), isNotEmpty);
  });

  testWidgets('al-Fatiha with tajweed colours (en)', (tester) async {
    await scene(
      tester,
      name: '76-tajweed-fatiha-en',
      home: const ReaderScreen(surah: 1),
    );
  });

  testWidgets('al-Ikhlas by verse, dark', (tester) async {
    await scene(
      tester,
      name: '77-tajweed-ikhlas-dark',
      dark: true,
      home: const ReaderScreen(surah: 112),
    );
  });

  testWidgets('the colour button opens the legend', (tester) async {
    await scene(
      tester,
      name: '78-tajweed-legend-en',
      tajweed: false,
      home: const ReaderScreen(surah: 2),
      after: () async {
        await tester.tap(find.byIcon(DeenIcons.contrast));
        await tester.pump(const Duration(milliseconds: 600));
        await settle(tester);
        expect(find.text('Colour the tajweed rules'), findsOneWidget);
        expect(find.text('Qalqalah'), findsOneWidget);
      },
    );
  });
}
