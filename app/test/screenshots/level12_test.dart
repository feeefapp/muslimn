// Level 12: the desktop shell at three window sizes (docs/plan.md workstream A).
// Run: flutter test test/screenshots/level12_test.dart
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslimn/src/features/quran/quran_home.dart';
import 'package:muslimn/src/features/quran/reader_screen.dart';
import 'package:muslimn/src/features/search/search_screen.dart';
import 'package:muslimn/src/features/shell/shell.dart';
import 'package:muslimn/src/ui/adaptive.dart';

import '../support/harness.dart';

const _algiers =
    '{"id":2507480,"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('window forms by width', () {
    expect(WindowForm.of(390), WindowForm.compact);
    expect(WindowForm.of(839), WindowForm.compact);
    expect(WindowForm.of(840), WindowForm.medium);
    expect(WindowForm.of(1199), WindowForm.medium);
    expect(WindowForm.of(1200), WindowForm.expanded);
  });

  Future<void> desk(
    WidgetTester tester, {
    required String name,
    required double width,
    required double height,
    int tab = 0,
    bool dark = false,
    String language = 'en',
  }) async {
    useWindow(tester, width: width, height: height);
    tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await loadFonts(tester);
    final services = await testServices(
      tester,
      now: algiersAfternoon,
      prefs: {
        'language': language,
        'theme': dark ? 'dark' : 'light',
        'onboarded': true,
        'place': _algiers,
      },
    );
    await pumpApp(tester, services, home: MuslimnShell(initialTab: tab));
    await shot(tester, name);
  }

  testWidgets('wide window has a sidebar, narrow has the tab bar', (t) async {
    await desk(t, name: '30-desktop-today-en', width: 1100, height: 760);
    expect(find.byType(ui.NavigationItem), findsNWidgets(4));
    expect(find.byType(ui.TabView), findsNothing);
    await t.pumpWidget(const SizedBox());

    await desk(t, name: '30-narrow-today-en', width: 700, height: 760);
    expect(find.byType(ui.TabView), findsOneWidget);
    expect(find.byType(ui.NavigationItem), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('desktop quran', (t) async {
    await desk(
      t,
      name: '31-desktop-quran-en',
      width: 1100,
      height: 760,
      tab: 1,
    );
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('expanded quran: list beside the reader', (t) async {
    await desk(
      t,
      name: '34-desktop-quran-pane-en',
      width: 1440,
      height: 900,
      tab: 1,
    );
    expect(find.byType(ReaderScreen), findsOneWidget);
    expect(find.byType(QuranHome), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('keyboard: Ctrl+2 opens the Quran, Ctrl+F opens search', (t) async {
    await desk(t, name: '35-keys', width: 1100, height: 760);
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.digit2);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(t);
    expect(find.byType(QuranHome), findsOneWidget);
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyF);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(t);
    expect(find.byType(SearchScreen), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('desktop qibla dark', (t) async {
    await desk(
      t,
      name: '32-desktop-qibla-en-dark',
      width: 1440,
      height: 900,
      tab: 2,
      dark: true,
    );
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('desktop settings arabic', (t) async {
    await desk(
      t,
      name: '33-desktop-settings-ar',
      width: 1100,
      height: 760,
      tab: 3,
      language: 'ar',
    );
    await t.pumpWidget(const SizedBox());
  });
}
