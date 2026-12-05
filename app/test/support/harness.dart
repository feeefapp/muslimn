import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:muslimn/src/app/app.dart';
import 'package:muslimn/src/audio/audio_backend.dart';
import 'package:muslimn/src/app/bootstrap.dart';
import 'package:muslimn/src/app/services.dart';
import 'package:muslimn/src/features/prayer/sky.dart';
import 'package:muslimn/src/auth/feeef_auth.dart';
import 'package:muslimn/src/data/ai_answer.dart';
import 'package:muslimn/src/data/models.dart';
import 'package:muslimn/src/notify/reminder.dart';
import 'package:muslimn/src/notify/scheduler.dart';
import 'package:muslimn/src/engine/engine.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 15:20 in Algiers (UTC+1) on Wednesday 2 December 2026.
final DateTime algiersAfternoon = DateTime.utc(2026, 12, 2, 14, 20);

/// A Feeef sign-in that succeeds at once, for screenshots and flow tests.
class FakeFeeefAuth implements FeeefAuth {
  FakeFeeefAuth({this.available = true, this.fail = false});

  @override
  final bool available;
  final bool fail;
  int signIns = 0;

  @override
  Future<Profile?> signIn() async {
    signIns++;
    if (fail) throw const FeeefAuthException('offline');
    return const Profile(name: 'Amina Benali', email: 'amina@example.com');
  }

  @override
  Future<String?> accessToken() async => 'fake-token';

  @override
  Future<void> signOut() async {}
}

/// A notification centre that remembers what it was asked to schedule.
class FakeScheduler implements ReminderScheduler {
  FakeScheduler({this.grant = true});

  bool grant;
  List<Reminder> pending = [];

  @override
  Future<bool> requestPermission() async => grant;

  @override
  Future<void> replaceAll(
    List<Reminder> reminders,
    ReminderText Function(Reminder) text,
  ) async => pending = reminders;

  @override
  Future<void> cancelAll() async => pending = [];

  /// Whether the fake platform lets reminders arrive on the minute.
  bool exact = true;
  int exactSettingsOpened = 0;

  @override
  Future<bool> canScheduleExactly() async => exact;

  @override
  Future<void> openExactAlarmSettings() async => exactSettingsOpened++;
}

/// Builds real services: the real bridge, the real base pack (installed from the bundled assets
/// into a temp directory), the real places list. Only the clock and the account are faked.
///
/// Runs in real time (`runAsync`): file and asset I/O never completes inside a test's fake clock.
Future<Services> testServices(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  DateTime? now,
  FeeefAuth? auth,
  AiAnswerClient? answers,
  ReminderScheduler? scheduler,
  Stream<double>? headings,
}) async {
  final services = await tester.runAsync(() async {
    SharedPreferences.setMockInitialValues(prefs);
    final dir = await Directory.systemTemp.createTemp('muslimn_test_');
    addTearDown(() => dir.delete(recursive: true));
    return Bootstrap.run(
      supportDir: dir,
      engine: _sharedEngine ??= FfiEngine.open(),
      bundle: rootBundle,
      trust: const TrustConfig(developmentKey: true),
      prefs: await SharedPreferences.getInstance(),
      auth: auth ?? FakeFeeefAuth(),
      answers: answers ?? const NoAiAnswers(),
      scheduler: scheduler ?? FakeScheduler(),
      headings: headings,
      audio: const SilentBackend(),
      now: () => now ?? algiersAfternoon,
    );
  });
  return services!;
}

Engine? _sharedEngine;

final _boundaryKey = GlobalKey();

/// Phone-sized view with iPhone-like safe areas.
void usePhone(WidgetTester tester, {double width = 390, double height = 844}) {
  const ratio = 3.0;
  tester.view
    ..devicePixelRatio = ratio
    ..physicalSize = Size(width * ratio, height * ratio)
    ..padding = const FakeViewPadding(top: 47 * ratio, bottom: 34 * ratio)
    ..viewPadding = const FakeViewPadding(top: 47 * ratio, bottom: 34 * ratio);
  addTearDown(tester.view.reset);
}

/// A desktop-sized window: no phone safe areas, 2x pixels.
void useWindow(
  WidgetTester tester, {
  double width = 1100,
  double height = 760,
}) {
  const ratio = 2.0;
  tester.view
    ..devicePixelRatio = ratio
    ..physicalSize = Size(width * ratio, height * ratio)
    ..padding = FakeViewPadding.zero
    ..viewPadding = FakeViewPadding.zero;
  addTearDown(tester.view.reset);
}

bool _fontsLoaded = false;

/// Registers the design package's fonts so screenshots render real glyphs, not test boxes.
/// Decodes Today's photos into the image cache, so a screenshot taken a moment later shows them
/// (a test clock never waits for the real decoder).
Future<void> loadPhotos(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final phase in SkyPhase.values) {
      final done = Completer<void>();
      final stream = ResizeImage(
        AssetImage(phase.asset),
        width: 1080,
      ).resolve(ImageConfiguration.empty);
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (_, _) {
          if (!done.isCompleted) done.complete();
          stream.removeListener(listener);
        },
        onError: (error, stack) {
          if (!done.isCompleted) done.completeError(error, stack);
        },
      );
      stream.addListener(listener);
      await done.future;
    }
  });
}

Future<void> loadFonts(WidgetTester tester) async {
  await loadPhotos(tester);
  if (_fontsLoaded) return;
  await tester.runAsync(() async {
    Future<void> load(String family, List<String> files) async {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(rootBundle.load(f));
      }
      await loader.load();
    }

    const base = 'packages/muslimn_design';
    await load('packages/muslimn_design/DeenSans', [
      '$base/fonts/dist/DeenSans-ExtraLight.ttf',
      '$base/fonts/dist/DeenSans-Light.ttf',
      '$base/fonts/dist/DeenSans-Medium.ttf',
    ]);
    await load('packages/muslimn_design/AmiriQuran', [
      '$base/fonts/dist/AmiriQuran-Regular.ttf',
    ]);
    await load('packages/muslimn_design/DeenIcons', [
      '$base/icons/dist/deen-icons.ttf',
    ]);
    // The kit's own face backs Deen Sans for any glyph it lacks.
    await load('packages/feeef_ui/IBM Plex Sans Arabic', [
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold'])
        'packages/feeef_ui/fonts/IBMPlexSansArabic-$w.ttf',
    ]);
  });
  _fontsLoaded = true;
}

/// Pumps the real app with [services] inside a boundary that screenshots can capture.
Future<void> pumpApp(
  WidgetTester tester,
  Services services, {
  Widget? home,
  bool transparent = false,
}) async {
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundaryKey,
      child: MuslimnApp(
        services: services,
        home: home,
        transparent: transparent,
      ),
    ),
  );
  await settle(tester);
}

/// Pumps any root widget inside the screenshot boundary (the boot splash sits above the app).
Future<void> pumpRoot(WidgetTester tester, Widget root) async {
  await tester.pumpWidget(RepaintBoundary(key: _boundaryKey, child: root));
  await settle(tester);
}

/// The kit paints an ambient pixel field that animates forever, so `pumpAndSettle` never ends:
/// pump a fixed second instead, long enough for pages, sheets and springs to land.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 24; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Saves the current frame as `docs/screenshots/<name>.png` at 3x.
Future<void> shot(WidgetTester tester, String name) async {
  await settle(tester);
  final boundary =
      _boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir =
        Platform.environment['MUSLIMN_SHOT_DIR'] ?? '../docs/screenshots';
    await Directory(dir).create(recursive: true);
    await File('$dir/$name.png').writeAsBytes(Uint8List.view(data!.buffer));
  });
}
