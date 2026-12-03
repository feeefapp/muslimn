// Level 2: the Quran, read from the real base pack through the Rust core.
// Run: flutter test test/screenshots/level2_test.dart
import 'package:muslimn/src/features/quran/ayah_sheet.dart';
import 'package:muslimn/src/ui/marker.dart';
import 'package:muslimn/src/features/quran/reader_screen.dart';
import 'package:muslimn/src/features/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

const _algiers =
    '{"id":2507480,"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> scene(
    WidgetTester tester, {
    required String name,
    required Widget home,
    String language = 'ar',
    bool dark = false,
    Map<String, Object> extra = const {},
    Future<void> Function()? after,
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

  testWidgets('surah list, arabic, light', (tester) async {
    await scene(
      tester,
      name: '05-quran-list-ar-light',
      home: const MuslimnShell(initialTab: 1),
      extra: {'lastRead': '2:255'},
    );
  });
  testWidgets('surah list, english, dark', (tester) async {
    await scene(
      tester,
      name: '05-quran-list-en-dark',
      language: 'en',
      dark: true,
      home: const MuslimnShell(initialTab: 1),
      extra: {'lastRead': '18:10'},
    );
  });
  testWidgets('juz list, english, light', (tester) async {
    await scene(
      tester,
      name: '05-quran-juz-en-light',
      language: 'en',
      home: const MuslimnShell(initialTab: 1),
      after: () async {
        await tester.tap(find.text('Juz').first);
        await settle(tester);
      },
    );
  });
  testWidgets('reader flow, arabic, light', (tester) async {
    await scene(
      tester,
      name: '06-reader-flow-ar-light',
      home: const ReaderScreen(surah: 2),
    );
  });
  testWidgets('reader flow al-fatiha, french, dark', (tester) async {
    await scene(
      tester,
      name: '06-reader-flow-fatiha-fr-dark',
      language: 'fr',
      dark: true,
      home: const ReaderScreen(surah: 1),
    );
  });
  testWidgets('reader verses, english, light', (tester) async {
    await scene(
      tester,
      name: '06-reader-verses-en-light',
      language: 'en',
      home: const ReaderScreen(surah: 112),
      extra: {
        'readerByVerse': true,
        'bookmarks': ['112:2'],
      },
    );
  });
  testWidgets('ayah sheet, arabic, light', (tester) async {
    await scene(
      tester,
      name: '07-ayah-sheet-ar-light',
      home: const ReaderScreen(surah: 2, initialAyah: 255),
      after: () async {
        final mark = find.byWidgetPredicate(
          (w) => w is AyahMark && w.number == 255,
        );
        await tester.ensureVisible(mark);
        await settle(tester);
        await tester.tap(mark);
        await settle(tester);
        expect(find.byType(AyahSheet), findsOneWidget);
      },
    );
  });
  testWidgets('ayah sheet, english, dark', (tester) async {
    await scene(
      tester,
      name: '07-ayah-sheet-en-dark',
      language: 'en',
      dark: true,
      home: const ReaderScreen(surah: 32, initialAyah: 15),
      extra: {
        'bookmarks': ['32:15'],
        'translation': '',
      },
      after: () async {
        final mark = find.byWidgetPredicate(
          (w) => w is AyahMark && w.number == 15,
        );
        await tester.ensureVisible(mark);
        await settle(tester);
        await tester.tap(mark);
        await settle(tester);
        expect(find.byType(AyahSheet), findsOneWidget);
      },
    );
  });
}
