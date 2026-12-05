// Level 15: the hadith library (docs/plan.md workstream E).
// Run: flutter test test/screenshots/level15_test.dart   (needs `make app-pack` first)
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslimn/src/data/hadith_repository.dart';
import 'package:muslimn/src/features/library/hadith_screens.dart';
import 'package:muslimn/src/features/library/library_home.dart';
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
    await pumpApp(tester, services, home: home);
    if (after != null) await after();
    await shot(tester, name);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('the bundled collections open with their real counts', (tester) async {
    usePhone(tester);
    final hadith = (await testServices(tester)).hadith;
    final counts = {for (final c in hadith.available()) c.id: c.count};
    expect(counts, {
      'hadith-bukhari': 7008,
      'hadith-muslim': 5362,
      'hadith-abudawud': 4590,
      'hadith-tirmidhi': 3891,
      'hadith-nasai': 5662,
      'hadith-ibnmajah': 4332,
      'hadith-malik': 1594,
      'hadith-darimi': 3367,
    });
    final first = hadith.get('hadith-bukhari', 1)!;
    expect(first.text, contains('الْأَعْمَالُ'));
    expect(first.text, isNot(contains('‏')));
    expect(hadith.get('hadith-bukhari', 7009), isNull);
    expect(hadith.range('hadith-malik', from: 1590, limit: 40), hasLength(5));

    final hits = hadith.search('hadith-bukhari', 'انما الاعمال بالنيات');
    expect(hits, isNotEmpty);
    expect(hits.map((h) => h.entry.number), contains(1));
    expect(hits.first.spans, isNotEmpty);
    expect(hadith.search('hadith-bukhari', '  '), isEmpty);
    expect(hadith.collection('hadith-nothing'), isNull);
    expect(
      hadith.collection('hadith-muslim')!.attribution,
      contains('Open-Hadith-Data'),
    );
    expect(
      hadith.collection('hadith-muslim')!.name('fr'),
      HadithRepository.names['hadith-muslim']!['fr'],
    );
  });

  testWidgets('library tab lists the books (en)', (tester) async {
    await scene(
      tester,
      name: '60-library-en',
      home: const MuslimnStack(label: 'Library', root: LibraryHome()),
      after: () async {
        expect(find.text('Sahih al-Bukhari'), findsOneWidget);
        expect(find.textContaining('7,008'), findsNothing); // 0-9 digits, no separators
        expect(find.textContaining('7008'), findsOneWidget);
      },
    );
  });

  testWidgets('a book, searched (ar, dark)', (tester) async {
    await scene(
      tester,
      name: '61-hadith-search-ar-dark',
      language: 'ar',
      dark: true,
      home: const MuslimnStack(
        label: 'Library',
        root: HadithBookScreen(pack: 'hadith-bukhari'),
      ),
      after: () async {
        await tester.enterText(find.byType(EditableText), 'الاعمال بالنيات');
        await settle(tester);
        expect(find.textContaining('1'), findsWidgets);
      },
    );
  });

  testWidgets('a hadith in full, ungraded (fr)', (tester) async {
    await scene(
      tester,
      name: '62-hadith-detail-fr',
      language: 'fr',
      home: const MuslimnStack(
        label: 'Library',
        root: HadithDetailScreen(pack: 'hadith-muslim', number: 1),
      ),
      after: () async {
        expect(find.textContaining('Sans degré'), findsOneWidget);
      },
    );
  });
}
