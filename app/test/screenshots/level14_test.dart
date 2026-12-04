// Level 14: recitation, player, reciter list and downloads (docs/plan.md workstream D).
// Run: flutter test test/screenshots/level14_test.dart   (needs `make app-pack` first)
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslimn/src/app/services.dart';
import 'package:muslimn/src/features/audio/player_bar.dart';
import 'package:muslimn/src/features/quran/reader_screen.dart';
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

  testWidgets('reader plays: bar, highlighted ayah (fr)', (tester) async {
    await scene(
      tester,
      name: '50-reader-playing-fr',
      home: const MuslimnStack(label: 'Quran', root: ReaderScreen(surah: 1)),
      after: () async {
        final audio = ServicesScope.of(tester.element(find.byType(ReaderScreen))).audio;
        await audio.play(1, 3);
        await settle(tester);
        expect(find.byType(PlayerBar), findsOneWidget);
        expect(audio.ayah, 3);
      },
    );
  });

  testWidgets('player in Arabic with Warsh note, dark, 0-9 digits', (tester) async {
    await scene(
      tester,
      name: '51-reader-playing-warsh-ar-dark',
      language: 'ar',
      dark: true,
      extra: {'reciter': 'warsh-dosary'},
      home: const MuslimnStack(label: 'Quran', root: ReaderScreen(surah: 112)),
      after: () async {
        final audio = ServicesScope.of(tester.element(find.byType(ReaderScreen))).audio;
        await audio.play(112, 2);
        await settle(tester);
        expect(find.textContaining('2'), findsWidgets);
        expect(find.textContaining('٢'), findsNothing);
      },
    );
  });

  testWidgets('reciter list', (tester) async {
    await scene(
      tester,
      name: '52-reciters',
      language: 'en',
      home: const MuslimnStack(label: 'Quran', root: ReaderScreen(surah: 1)),
      after: () async {
        showReciterSheet(tester.element(find.byType(ReaderScreen)));
        await settle(tester);
        expect(find.textContaining('Warsh'), findsWidgets);
      },
    );
  });

  testWidgets('audio storage screen', (tester) async {
    await scene(
      tester,
      name: '53-audio-storage',
      language: 'en',
      home: const MuslimnStack(label: 'Settings', root: AudioStorageScreen()),
    );
  });

  testWidgets('settings show reciter and storage', (tester) async {
    await scene(
      tester,
      name: '54-settings-audio',
      language: 'en',
      home: const MuslimnStack(label: 'Settings', root: SettingsScreen()),
      after: () async {
        await tester.scrollUntilVisible(
          find.text('Recitations on this device'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
      },
    );
  });
}
