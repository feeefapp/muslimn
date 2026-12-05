// Level 16: adhkar and duas (docs/plan.md workstream F).
// Run: flutter test test/screenshots/level16_test.dart   (needs `make app-pack` first)
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslimn/src/features/library/adhkar_screens.dart';
import 'package:muslimn/src/features/library/library_home.dart';
import 'package:muslimn/src/ui/kit.dart';

import '../support/harness.dart';

const _algiers =
    '{"id":2507480,"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}';

/// The normalization the search uses, enough to compare a cut with its source.
String _norm(String t) => t
    .replaceAll(RegExp('[ً-ٰٟـ‏]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> scene(
    WidgetTester tester, {
    required String name,
    required Widget Function(AdhkarSectionLookup) home,
    String language = 'en',
    bool dark = false,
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
        'place': _algiers,
      },
    );
    await pumpApp(
      tester,
      services,
      home: home((id) => services.adhkar.sections().firstWhere((s) => s.id == id)),
    );
    if (after != null) await after();
    await shot(tester, name);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('the adhkar pack: every text comes from its source', (tester) async {
    usePhone(tester);
    final services = await testServices(tester);
    final adhkar = services.adhkar;
    final sections = adhkar.sections();
    expect(sections.map((s) => s.id), [
      'morning-evening',
      'after-prayer',
      'sleep-waking',
      'home',
      'food',
      'purity',
      'travel',
      'distress',
      'quran-duas',
    ]);
    var total = 0;
    var quran = 0;
    for (final s in sections) {
      final items = adhkar.items(s.id);
      expect(items, isNotEmpty, reason: s.id);
      for (final item in items) {
        total++;
        final text = adhkar.arabic(item);
        expect(text.trim(), isNotEmpty, reason: item.id);
        expect(item.count, greaterThan(0));
        if (item.quran != null) {
          quran++;
          expect(item.sourcePack, isNull);
          continue;
        }
        // A hadith excerpt must occur in the hadith it cites (typed one-word phrases excepted:
        // those say "sabbaha" in the hadith, "subhana" in the dhikr).
        final source = services.hadith.get(item.sourcePack!, item.sourceNumber!);
        expect(source, isNotNull, reason: item.id);
        final phrases = {'سبحان الله', 'الحمد لله', 'الله اكبر', 'بسم الله'};
        if (!phrases.contains(_norm(text))) {
          expect(_norm(source!.text), contains(_norm(text)), reason: item.id);
        }
      }
    }
    expect(total, 36);
    expect(quran, 14);
    // The Quran items resolve to the Quran's own words.
    final kursi = adhkar.items('morning-evening').first;
    expect(kursi.quran, [2, 255, 255]);
    expect(_norm(adhkar.arabic(kursi)), contains('الحي القيوم'));
    expect(_norm(adhkar.arabic(adhkar.items('sleep-waking')[2])), contains('امن الرسول'));
  });

  testWidgets('library lists adhkar above the hadith (en)', (tester) async {
    await scene(
      tester,
      name: '63-library-adhkar-en',
      home: (_) => const MuslimnStack(label: 'Library', root: LibraryHome()),
      after: () async {
        expect(find.text('Morning and evening'), findsOneWidget);
        expect(find.text('Sahih al-Bukhari'), findsOneWidget);
      },
    );
  });

  testWidgets('morning adhkar count down (en)', (tester) async {
    await scene(
      tester,
      name: '64-adhkar-morning-en',
      home: (s) => MuslimnStack(
        label: 'Library',
        root: AdhkarSectionScreen(section: s('morning-evening')),
      ),
      after: () async {
        expect(find.text('Tap to count'), findsWidgets);
        expect(find.text('3 / 3'), findsWidgets);
        await tester.tap(find.text('3 / 3').first);
        await settle(tester);
        expect(find.text('2 / 3'), findsOneWidget);
        await tester.tap(find.text('Tap to count').first);
        await settle(tester);
        expect(find.text('Done'), findsOneWidget);
      },
    );
  });

  testWidgets('after the prayer (ar, dark)', (tester) async {
    await scene(
      tester,
      name: '65-adhkar-after-prayer-ar-dark',
      language: 'ar',
      dark: true,
      home: (s) => MuslimnStack(
        label: 'Library',
        root: AdhkarSectionScreen(section: s('after-prayer')),
      ),
    );
  });
}

typedef AdhkarSectionLookup = dynamic Function(String id);
