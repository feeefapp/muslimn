// Level 13: translations and tafsir from the bundled edition packs (docs/plan.md workstream B).
// Run: flutter test test/screenshots/level13_test.dart   (needs `make app-pack` first)
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslimn/src/data/edition_repository.dart';
import 'package:muslimn/src/features/quran/ayah_sheet.dart';
import 'package:muslimn/src/features/quran/reader_screen.dart';
import 'package:muslimn/src/features/settings/about_screen.dart';
import 'package:muslimn/src/features/settings/settings_screen.dart';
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
    String language = 'fr',
    bool dark = false,
    Map<String, Object> extra = const {},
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
        ...extra,
      },
    );
    await pumpApp(tester, services, home: home);
    if (after != null) await after();
    await shot(tester, name);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('the three bundled editions open and answer', (tester) async {
    usePhone(tester);
    final services = await testServices(tester);
    final editions = services.editions;
    expect(editions.available(EditionKind.translation).map((e) => e.id), [
      'tr-fr-hamidullah',
      'tr-en-saheeh',
    ]);
    expect(editions.available(EditionKind.tafsir).map((e) => e.id), [
      'tafsir-ar-muyassar',
    ]);
    final fr = editions.edition('tr-fr-hamidullah')!;
    expect(fr.language, 'fr');
    expect(fr.attribution, contains('QuranEnc'));

    final first = editions.entry('tr-fr-hamidullah', 1, 1)!;
    expect(first.text, startsWith('Au nom d'));
    expect(editions.surah('tr-en-saheeh', 2), hasLength(286));
    expect(editions.entry('tafsir-ar-muyassar', 112, 1)!.text, isNotEmpty);
    expect(editions.entry('tr-fr-hamidullah', 1, 8), isNull);

    final hits = editions.search('tr-en-saheeh', 'merciful');
    expect(hits, isNotEmpty);
    expect(hits.first.spans, isNotEmpty);
    expect(editions.search('tr-en-saheeh', '   '), isEmpty);
    // An edition that is not installed is simply absent.
    expect(editions.edition('tr-xx-nothing'), isNull);
  });

  testWidgets('French reader shows Hamidullah under the ayat', (tester) async {
    await scene(
      tester,
      name: '40-reader-translation-fr',
      home: const MuslimnStack(label: 'Quran', root: ReaderScreen(surah: 1)),
      after: () async => expect(find.textContaining('Au nom d'), findsWidgets),
    );
  });

  testWidgets('English reader with Saheeh, dark', (tester) async {
    await scene(
      tester,
      name: '41-reader-translation-en-dark',
      language: 'en',
      dark: true,
      home: const MuslimnStack(label: 'Quran', root: ReaderScreen(surah: 112)),
      after: () async => expect(find.textContaining('One'), findsWidgets),
    );
  });

  testWidgets('Arabic reader has no translation by default', (tester) async {
    await scene(
      tester,
      name: '42-reader-no-translation-ar',
      language: 'ar',
      home: const MuslimnStack(label: 'Quran', root: ReaderScreen(surah: 1)),
    );
    expect(find.textContaining('Au nom d'), findsNothing);
  });

  testWidgets('ayah sheet: translation and tafsir (fr)', (tester) async {
    final services = await testServices(tester); // only to read the ayah
    final ayah = services.quran.ayah(2, 255);
    await tester.pumpWidget(const SizedBox());
    await scene(
      tester,
      name: '43-ayah-sheet-translation-tafsir-fr',
      home: const MuslimnStack(
        label: 'Quran',
        root: ReaderScreen(surah: 2, initialAyah: 255),
      ),
      after: () async {
        final context = tester.element(find.byType(ReaderScreen));
        showAyahSheet(context, ayah);
        await settle(tester);
      },
    );
  });

  testWidgets('settings offer the translation choice', (tester) async {
    await scene(
      tester,
      name: '44-settings-translation-fr',
      home: const MuslimnStack(label: 'Settings', root: SettingsScreen()),
    );
  });

  testWidgets('every edition covers all 6236 ayat; search is fast (B8)', (tester) async {
    usePhone(tester);
    final services = await testServices(tester);
    final editions = services.editions;
    for (final id in EditionRepository.bundledIds) {
      var covered = 0;
      for (var surah = 1; surah <= 114; surah++) {
        final ayat = services.quran.surah(surah).ayahCount;
        for (var a = 1; a <= ayat; a++) {
          if (editions.entry(id, surah, a) != null) covered++;
        }
      }
      expect(covered, 6236, reason: id);
    }
    final watch = Stopwatch()..start();
    for (final id in EditionRepository.bundledIds) {
      editions.search(id, id.startsWith('tafsir') ? 'الله' : 'allah');
    }
    expect(watch.elapsedMilliseconds, lessThan(150));
  });

  testWidgets('About credits every edition', (tester) async {
    await scene(
      tester,
      name: '45-about-editions',
      language: 'en',
      home: const MuslimnStack(label: 'Settings', root: AboutScreen()),
    );
  });
}
