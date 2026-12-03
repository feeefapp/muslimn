// The macOS menu bar: the title it writes, the host that talks to the native item, the panel, and
// the Mac section of Settings.
import 'package:muslimn/src/features/settings/settings_screen.dart';
import 'package:muslimn/src/menubar/anchor.dart';
import 'package:muslimn/src/menubar/host.dart';
import 'package:muslimn/src/menubar/login_item.dart';
import 'package:muslimn/src/menubar/panel.dart';
import 'package:muslimn/src/menubar/title.dart';
import 'package:muslimn/src/ui/kit.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';

const _algiers =
    '{"id":2507480,"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 15:20 in Algiers: Asr (15:13) has started, so Maghrib at 17:32 is next.
  const english = Locale('en');

  group('title', () {
    testWidgets('names the next prayer and the time left', (tester) async {
      final s = await testServices(
        tester,
        prefs: {'language': 'en', 'place': _algiers},
      );
      final shown = menuBarTitle(
        settings: s.settings,
        prayer: s.prayer,
        now: algiersAfternoon,
        device: english,
      );
      expect(shown!.title, 'Maghrib in 2 h 12 min');
      expect(shown.tooltip, 'Maghrib 17:32');
    });

    testWidgets('rolls over to tomorrow’s Fajr after Isha', (tester) async {
      final s = await testServices(
        tester,
        prefs: {'language': 'en', 'place': _algiers},
      );
      // 21:00 in Algiers.
      final shown = menuBarTitle(
        settings: s.settings,
        prayer: s.prayer,
        now: DateTime.utc(2026, 12, 2, 20),
        device: english,
      );
      expect(shown!.title, startsWith('Fajr in 9 h'));
    });

    testWidgets('counts a part minute up, never down', (tester) async {
      final s = await testServices(
        tester,
        prefs: {'language': 'en', 'place': _algiers},
      );
      final shown = menuBarTitle(
        settings: s.settings,
        prayer: s.prayer,
        // One second before Maghrib reads "1 min", not "0 min".
        now: DateTime.utc(2026, 12, 2, 16, 31, 20),
        device: english,
      );
      expect(shown!.title, anyOf('Maghrib in 1 min', 'Maghrib in 2 min'));
    });

    testWidgets('follows the language and the numerals', (tester) async {
      final arabic = await testServices(
        tester,
        prefs: {'language': 'ar', 'place': _algiers, 'arabicIndicDigits': true},
      );
      final indic = menuBarTitle(
        settings: arabic.settings,
        prayer: arabic.prayer,
        now: algiersAfternoon,
        device: english,
      )!;
      expect(indic.title, startsWith('المغرب'));
      expect(indic.title, contains(RegExp('[٠-٩]')));
      expect(indic.title, isNot(contains(RegExp('[0-9]'))));

      await arabic.settings.setArabicIndicDigits(false);
      final western = menuBarTitle(
        settings: arabic.settings,
        prayer: arabic.prayer,
        now: algiersAfternoon,
        device: english,
      )!;
      expect(western.title, contains(RegExp('[0-9]')));

      await arabic.settings.setLanguage('fr');
      final french = menuBarTitle(
        settings: arabic.settings,
        prayer: arabic.prayer,
        now: algiersAfternoon,
        device: english,
      )!;
      expect(french.title, 'Maghrib dans 2 h 12 min');
    });

    testWidgets('follows the device language when none is chosen', (
      tester,
    ) async {
      final s = await testServices(tester, prefs: {'place': _algiers});
      final shown = menuBarTitle(
        settings: s.settings,
        prayer: s.prayer,
        now: algiersAfternoon,
        device: const Locale('fr', 'DZ'),
      );
      expect(shown!.title, 'Maghrib dans 2 h 12 min');
      // A language the app does not speak falls back to English.
      final other = menuBarTitle(
        settings: s.settings,
        prayer: s.prayer,
        now: algiersAfternoon,
        device: const Locale('de'),
      );
      expect(other!.title, 'Maghrib in 2 h 12 min');
    });

    testWidgets('says nothing until a place is chosen', (tester) async {
      final s = await testServices(tester, prefs: {'language': 'en'});
      expect(
        menuBarTitle(
          settings: s.settings,
          prayer: s.prayer,
          now: algiersAfternoon,
          device: english,
        ),
        isNull,
      );
    });
  });

  group('host', () {
    late List<MethodCall> sent;

    setUp(() {
      sent = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel(MenuBarHost.channelName),
            (call) async {
              sent.add(call);
              return null;
            },
          );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel(MenuBarHost.channelName),
            null,
          );
    });

    Map<Object?, Object?> lastApply() =>
        sent.lastWhere((c) => c.method == 'apply').arguments
            as Map<Object?, Object?>;

    testWidgets('sends the title, and follows settings saved elsewhere', (
      tester,
    ) async {
      final s = await testServices(
        tester,
        prefs: {'language': 'en', 'place': _algiers},
      );
      final host = MenuBarHost(services: s);
      await tester.runAsync(host.start);
      addTearDown(host.dispose);

      expect(lastApply(), {
        'visible': true,
        'title': 'Maghrib in 2 h 12 min',
        'tooltip': 'Maghrib 17:32',
        'hideDock': false,
        'appearance': 'system',
      });

      // The main window saves new choices; the item reads them on `reload`.
      SharedPreferences.setMockInitialValues({
        'flutter.language': 'fr',
        'flutter.place': _algiers,
        'flutter.menuBarCountdown': false,
        'flutter.hideDockIcon': true,
        'flutter.theme': 'dark',
      });
      await tester.runAsync(
        () => host.services.settings.reload(), // the plugin's cache
      );
      await tester.runAsync(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
              MenuBarHost.channelName,
              const StandardMethodCodec().encodeMethodCall(
                const MethodCall('reload'),
              ),
              (_) {},
            ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      final applied = lastApply();
      expect(applied['title'], '');
      expect(applied['hideDock'], true);
      expect(applied['appearance'], 'dark');
    });

    testWidgets('hides the item, and the Dock icon needs the item', (
      tester,
    ) async {
      final s = await testServices(
        tester,
        prefs: {
          'language': 'en',
          'place': _algiers,
          'menuBar': false,
          'hideDockIcon': true,
        },
      );
      final host = MenuBarHost(services: s);
      await tester.runAsync(host.start);
      addTearDown(host.dispose);
      final args = lastApply();
      expect(args['visible'], false);
      // Without the menu bar item there would be no way back in.
      expect(args['hideDock'], false);
    });

    testWidgets('a panel that opens starts at the current minute', (
      tester,
    ) async {
      final s = await testServices(
        tester,
        prefs: {'language': 'en', 'place': _algiers},
      );
      final host = MenuBarHost(services: s);
      addTearDown(host.dispose);
      var bumps = 0;
      host.opened.addListener(() => bumps++);
      await tester.runAsync(host.start);
      await tester.runAsync(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
              MenuBarHost.channelName,
              const StandardMethodCodec().encodeMethodCall(
                const MethodCall('opened'),
              ),
              (_) {},
            ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      expect(bumps, 1);
      expect(host.anchorX.value, isNull);
    });

    testWidgets('the arrow points where the native side says', (tester) async {
      final s = await testServices(
        tester,
        prefs: {'language': 'en', 'place': _algiers},
      );
      final host = MenuBarHost(services: s);
      addTearDown(host.dispose);
      await tester.runAsync(host.start);
      await tester.runAsync(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
              MenuBarHost.channelName,
              const StandardMethodCodec().encodeMethodCall(
                const MethodCall('opened', {'anchorX': 120}),
              ),
              (_) {},
            ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      expect(host.anchorX.value, 120);
    });
  });

  group('login item', () {
    const channel = MethodChannel('muslimn/mac');
    late List<MethodCall> sent;
    late Object? Function(MethodCall call) answer;

    setUp(() {
      sent = [];
      answer = (_) => 'off';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            sent.add(call);
            return answer(call);
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('reads the state the system keeps', () async {
      for (final (name, state) in [
        ('on', LoginItemState.on),
        ('off', LoginItemState.off),
        ('approval', LoginItemState.approval),
        ('unavailable', LoginItemState.unavailable),
        ('something new', LoginItemState.off),
      ]) {
        answer = (_) => name;
        expect(await const LoginItem().state(), state, reason: name);
      }
      expect(sent.every((c) => c.method == 'loginItem'), isTrue);
    });

    test('the switch shows on while the entry waits for approval', () {
      expect(LoginItemState.on.checked, isTrue);
      expect(LoginItemState.approval.checked, isTrue);
      expect(LoginItemState.off.checked, isFalse);
      expect(LoginItemState.unavailable.checked, isFalse);
    });

    test('turning it on sends true and returns where it stands', () async {
      answer = (_) => 'approval';
      expect(await const LoginItem().set(true), LoginItemState.approval);
      expect(sent.single.method, 'setLoginItem');
      expect(sent.single.arguments, true);
    });

    test('an old macOS (no handler) reads as unavailable', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      expect(await const LoginItem().state(), LoginItemState.unavailable);
    });

    test('refusals reach the caller', () async {
      answer = (_) => throw PlatformException(code: 'login_item');
      await expectLater(
        const LoginItem().set(true),
        throwsA(isA<PlatformException>()),
      );
    });

    test('opens System Settings', () async {
      answer = (_) => null;
      await const LoginItem().openSettings();
      expect(sent.single.method, 'openLoginItems');
    });
  });

  group('settings', () {
    testWidgets('default on, saved, and the Dock icon follows the item', (
      tester,
    ) async {
      final s = await testServices(tester);
      expect(s.settings.menuBar, true);
      expect(s.settings.menuBarCountdown, true);
      expect(s.settings.hideDockIcon, false);

      await s.settings.setHideDockIcon(true);
      expect(s.settings.hideDockIcon, true);
      await s.settings.setMenuBar(false);
      expect(s.settings.hideDockIcon, false);
      await s.settings.setMenuBar(true);
      expect(s.settings.hideDockIcon, true);
    });

    testWidgets('only the Mac shows the Mac section', (tester) async {
      usePhone(tester);
      await loadFonts(tester);
      final s = await testServices(
        tester,
        prefs: {'language': 'en', 'place': _algiers, 'onboarded': true},
      );
      await pumpApp(
        tester,
        s,
        home: const MuslimnStack(label: 'Settings', root: SettingsScreen()),
      );
      expect(find.text('Show in the menu bar'), findsNothing);
      await tester.pumpWidget(const SizedBox());

      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await pumpApp(
        tester,
        s,
        home: const MuslimnStack(label: 'Settings', root: SettingsScreen()),
      );
      expect(find.text('Show in the menu bar'), findsOneWidget);
      expect(find.text('Next prayer beside the icon'), findsOneWidget);
      expect(find.text('Hide the Dock icon'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    group('open at login', () {
      const channel = MethodChannel('muslimn/mac');
      late List<MethodCall> sent;
      late String state;

      setUp(() {
        sent = [];
        state = 'off';
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              if (call.method == 'setChrome') return null; // the window colour, not the login item
              sent.add(call);
              if (call.method == 'setLoginItem') {
                state = call.arguments == true ? 'on' : 'off';
              }
              return call.method == 'openLoginItems' ? null : state;
            });
      });

      Future<void> openSettings(WidgetTester tester) async {
        // Set and cleared inside the test: the framework checks it is unset when the test ends.
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        usePhone(tester);
        await loadFonts(tester);
        final s = await testServices(
          tester,
          prefs: {'language': 'en', 'place': _algiers, 'onboarded': true},
        );
        await pumpApp(
          tester,
          s,
          home: const MuslimnStack(label: 'Settings', root: SettingsScreen()),
        );
      }

      testWidgets('switches the login item on and off', (tester) async {
        await openSettings(tester);
        expect(find.text('Open at login'), findsOneWidget);
        expect(sent.first.method, 'loginItem');

        final toggle = find.byWidgetPredicate(
          (w) => w is ui.SlideSwitch && w.label == 'Open at login',
        );
        await tester.ensureVisible(toggle);
        await settle(tester);
        await tester.tap(toggle);
        await settle(tester);
        expect(
          sent.where((c) => c.method == 'setLoginItem').map((c) => c.arguments),
          contains(true),
        );
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('asks for approval in System Settings when macOS does', (
        tester,
      ) async {
        state = 'approval';
        await openSettings(tester);
        expect(find.text('Open Login Items'), findsOneWidget);
        expect(find.textContaining('under Login Items'), findsOneWidget);

        await tester.ensureVisible(find.text('Open Login Items'));
        await settle(tester);
        await tester.tap(find.text('Open Login Items'));
        await settle(tester);
        expect(sent.last.method, 'openLoginItems');
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('is hidden where macOS cannot do it', (tester) async {
        state = 'unavailable';
        await openSettings(tester);
        expect(find.text('Open at login'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      });
    });
  });

  group('panel', () {
    void usePanel(WidgetTester tester) {
      const ratio = 2.0;
      tester.view
        ..devicePixelRatio = ratio
        ..physicalSize = Size(
          MenuBarPanel.windowSize.width * ratio,
          MenuBarPanel.windowSize.height * ratio,
        )
        ..padding = FakeViewPadding.zero
        ..viewPadding = FakeViewPadding.zero;
      addTearDown(tester.view.reset);
    }

    Future<List<String>> open(
      WidgetTester tester, {
      required Map<String, Object> prefs,
      DateTime? now,
      VoidCallback? onOpen,
      VoidCallback? onQuit,
      double? anchorX,
      String? shotName,
    }) async {
      usePanel(tester);
      await loadFonts(tester);
      final s = await testServices(tester, prefs: prefs, now: now);
      final taps = <String>[];
      await pumpApp(
        tester,
        s,
        transparent: true,
        home: MenuBarPanel(
          onOpenApp: onOpen ?? () => taps.add('open'),
          onQuit: onQuit ?? () => taps.add('quit'),
          anchorX: anchorX,
        ),
      );
      if (shotName != null) await shot(tester, shotName);
      return taps;
    }

    testWidgets('shows the next prayer, the day, and the actions', (
      tester,
    ) async {
      final taps = await open(
        tester,
        prefs: {'language': 'en', 'place': _algiers, 'onboarded': true},
        shotName: '22-menubar-en-light',
      );
      expect(find.text('Maghrib'), findsWidgets);
      expect(find.text('17:32'), findsWidgets);
      for (final name in ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Isha']) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('Wednesday 2 December'), findsOneWidget);
      expect(find.text('Algiers'), findsOneWidget);

      await tester.tap(find.text('Quit'));
      await tester.tap(find.text('Open مسلمٌ'));
      expect(taps, ['quit', 'open']);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the arrow sits where the icon is, near the edge too', (
      tester,
    ) async {
      await open(
        tester,
        prefs: {'language': 'en', 'place': _algiers, 'onboarded': true},
        anchorX: 300,
        shotName: '22-menubar-en-light-anchor-right',
      );
      expect(find.text('Maghrib'), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Arabic and dark', (tester) async {
      await open(
        tester,
        prefs: {
          'language': 'ar',
          'theme': 'dark',
          'place': _algiers,
          'onboarded': true,
        },
        now: DateTime.utc(2026, 12, 2, 20), // 21:00, night
        shotName: '22-menubar-ar-dark',
      );
      expect(find.text('الفجر'), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('French at dawn', (tester) async {
      await open(
        tester,
        prefs: {'language': 'fr', 'place': _algiers, 'onboarded': true},
        now: DateTime.utc(2026, 12, 2, 5, 45),
        shotName: '22-menubar-fr-light',
      );
      expect(find.text('Quitter'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('asks for a place before it can show times', (tester) async {
      await open(
        tester,
        prefs: {'language': 'en'},
        shotName: '22-menubar-no-place-en-light',
      );
      expect(
        find.text('Choose your city in the app to see prayer times here.'),
        findsOneWidget,
      );
      expect(find.text('Open مسلمٌ'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('outline', () {
    final size = MenuBarPanel.windowSize;

    test('the arrow is part of the panel, the rest of the strip is empty', () {
      final path = PanelOutline.path(size, 100);
      // Inside the arrow, just under its tip.
      expect(path.contains(const Offset(100, 6)), isTrue);
      // Beside the arrow, in the strip above the panel.
      expect(path.contains(const Offset(60, 4)), isFalse);
      expect(path.contains(const Offset(140, 4)), isFalse);
      // The panel proper, and outside its rounded corner.
      expect(
        path.contains(const Offset(60, PanelOutline.anchorHeight + 30)),
        isTrue,
      );
      expect(
        path.contains(const Offset(1, PanelOutline.anchorHeight + 1)),
        isFalse,
      );
      expect(path.getBounds().top, lessThan(PanelOutline.anchorHeight / 2));
    });

    test('the arrow keeps clear of the corners', () {
      final left = PanelOutline.path(size, 2).getBounds();
      final right = PanelOutline.path(size, size.width - 2).getBounds();
      expect(left.left, 0);
      expect(right.right, size.width);
      // Nothing of the arrow reaches into a corner's curve.
      expect(PanelOutline.path(size, 2).contains(const Offset(8, 4)), isFalse);
      expect(
        PanelOutline.path(
          size,
          size.width - 2,
        ).contains(Offset(size.width - 8, 4)),
        isFalse,
      );
    });

    test('no anchor centres the arrow', () {
      expect(
        PanelOutline.path(size, null).contains(Offset(size.width / 2, 6)),
        isTrue,
      );
    });
  });
}
