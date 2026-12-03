// Level 3: search over the real Quran text, with highlighted matches.
// Run: flutter test test/screenshots/level3_test.dart
import 'package:muslimn/src/features/search/search_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> search(
    WidgetTester tester, {
    required String name,
    String? query,
    String language = 'ar',
    bool dark = false,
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
      },
    );
    await pumpApp(tester, services, home: const SearchScreen());
    if (query != null) {
      await tester.enterText(find.byType(EditableText), query);
      await settle(tester);
    }
    await shot(tester, name);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('empty, arabic, light', (tester) async {
    await search(tester, name: '08-search-empty-ar-light');
  });
  testWidgets('results, arabic, light', (tester) async {
    await search(tester, name: '08-search-results-ar-light', query: 'صبر');
  });
  testWidgets('results typed without marks, french, dark', (tester) async {
    await search(
      tester,
      name: '08-search-results-fr-dark',
      query: 'الرحمن',
      language: 'fr',
      dark: true,
    );
  });
  testWidgets('no results, english, light', (tester) async {
    await search(
      tester,
      name: '08-search-none-en-light',
      query: 'zzzz',
      language: 'en',
    );
  });
}
