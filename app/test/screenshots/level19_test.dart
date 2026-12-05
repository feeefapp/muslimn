// Level 19: the offline map (docs/plan.md H2).
// Run: flutter test test/screenshots/level19_test.dart   (needs `make app-pack` first)
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslimn/src/data/map_repository.dart';
import 'package:muslimn/src/features/library/library_home.dart';
import 'package:muslimn/src/features/library/map_screen.dart';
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
    await tester.pump(const Duration(milliseconds: 300));
    if (after != null) await after();
    await shot(tester, name);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('the pack answers by box and thins out when zoomed out', (
    tester,
  ) async {
    usePhone(tester);
    final services = await testServices(tester);
    final watch = Stopwatch()..start();
    final city = services.map.features(
      south: 36.6,
      west: 2.9,
      north: 36.9,
      east: 3.3,
      zoom: 11,
    );
    watch.stop();
    expect(city.where((f) => f.layer == MapLayer.road), isNotEmpty);
    expect(city.where((f) => f.layer == MapLayer.coast), isNotEmpty);
    expect(watch.elapsedMilliseconds, lessThan(500));
    final country = services.map.features(
      south: 18,
      west: -9,
      north: 38,
      east: 12,
      zoom: 5,
    );
    // Zoomed out: cities and big roads only.
    expect(
      country.where((f) => f.layer == MapLayer.place).every((f) => f.kind == 0),
      isTrue,
    );
    expect(
      country.where((f) => f.layer == MapLayer.road).every((f) => f.kind <= 1),
      isTrue,
    );
    expect(
      country.any(
        (f) =>
            f.displayName('en') == 'Algiers' ||
            f.displayName('fr') == 'Alger' ||
            f.displayName('ar') == 'الجزائر',
      ),
      isTrue,
    );
  });

  testWidgets('the map around Algiers (en)', (tester) async {
    await scene(
      tester,
      name: '72-map-en',
      home: const MuslimnStack(label: 'Library', root: MapScreen()),
      after: () async {
        expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      },
    );
  });

  testWidgets('the map (ar, dark)', (tester) async {
    await scene(
      tester,
      name: '73-map-ar-dark',
      language: 'ar',
      dark: true,
      home: const MuslimnStack(label: 'Library', root: MapScreen()),
    );
  });

  testWidgets('zooming out and dragging moves the view', (tester) async {
    await scene(
      tester,
      name: '74-map-zoomed-out',
      home: const MuslimnStack(label: 'Library', root: MapScreen()),
      after: () async {
        await tester.tap(find.bySemanticsLabel('Zoom out'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.bySemanticsLabel('Zoom out'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.drag(find.byType(OfflineMap), const Offset(-60, 40));
        await tester.pump(const Duration(milliseconds: 400));
      },
    );
  });

  testWidgets('the library lists the map row', (tester) async {
    await scene(
      tester,
      name: '75-library-map-en',
      home: const MuslimnStack(label: 'Library', root: LibraryHome()),
      after: () async {
        expect(find.text('Offline map'), findsOneWidget);
      },
    );
  });
}
