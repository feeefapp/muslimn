import 'dart:math' as math;
// The compass stream's smoothing, and the qibla screen driven by a live heading.
import 'dart:async';

import 'package:muslimn/src/features/qibla/qibla_screen.dart';
import 'package:muslimn/src/sensors/heading.dart';
import 'package:muslimn/src/ui/kit.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

const _algiers =
    '{"id":2507480,"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}';

double _arc(double a, double b) => ((b - a + 540) % 360) - 180;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('smoothHeadings', () {
    late StreamController<double> raw;
    late List<double> out;

    setUp(() => raw = StreamController<double>.broadcast());
    tearDown(() => raw.close());

    Future<void> feed(Iterable<double> values) async {
      for (final v in values) {
        raw.add(v);
        await Future<void>.delayed(Duration.zero);
      }
    }

    test(
      'the first reading goes straight through, wrapped into 0..360',
      () async {
        out = [];
        smoothHeadings(raw.stream).listen(out.add);
        await feed([-30]);
        expect(out, [330]);
      },
    );

    test('crossing north goes the short way round', () async {
      out = [];
      smoothHeadings(raw.stream).listen(out.add);
      await feed([350, ...List.filled(30, 10.0)]);
      expect(out.first, 350);
      // Every step after the first lands between 350 and 10 going through 0, never near 180.
      for (final v in out) {
        expect(v < 20 || v > 340, isTrue, reason: '$v swung the long way');
      }
      expect(_arc(out.last, 10).abs(), lessThan(1));
    });

    test('a small wobble is not passed on', () async {
      out = [];
      smoothHeadings(raw.stream, minStep: 1).listen(out.add);
      await feed([100, 100.2, 99.9, 100.3, 99.8]);
      expect(out, [100]);
    });

    test('a real turn is followed, steadily rather than in one jump', () async {
      out = [];
      smoothHeadings(raw.stream).listen(out.add);
      await feed([0, ...List.filled(40, 90.0)]);
      expect(out.length, greaterThan(5));
      for (var i = 1; i < out.length; i++) {
        expect(out[i], greaterThan(out[i - 1]));
      }
      expect(out.last, closeTo(90, 1));
      expect(
        out[1],
        lessThan(45),
        reason: 'the first step is only part of the turn',
      );
    });

    test('readings that are not numbers are dropped', () async {
      out = [];
      smoothHeadings(raw.stream).listen(out.add);
      await feed([double.nan, double.infinity, 45]);
      expect(out, [45]);
    });

    test(
      'each listener starts fresh, and the sensor stops with the last one',
      () async {
        final smooth = smoothHeadings(raw.stream);
        final a = <double>[];
        final subA = smooth.listen(a.add);
        await feed([10]);
        final b = <double>[];
        final subB = smooth.listen(b.add);
        await feed([200]);
        expect(a.first, 10);
        expect(b.first, 200, reason: 'a late listener is not dragged from 10');
        await subA.cancel();
        expect(raw.hasListener, isTrue);
        await subB.cancel();
        expect(raw.hasListener, isFalse);
      },
    );

    test('ends when the sensor ends, and survives a sensor error', () async {
      out = [];
      var done = false;
      smoothHeadings(raw.stream).listen(out.add, onDone: () => done = true);
      raw.addError(StateError('sensor hiccup'));
      await feed([20]);
      await raw.close();
      await Future<void>.delayed(Duration.zero);
      expect(out, [20]);
      expect(done, isTrue);
    });
  });

  group('the qibla screen with a live heading', () {
    testWidgets('starts on the static dial, then follows the phone', (
      tester,
    ) async {
      usePhone(tester);
      await loadFonts(tester);
      final headings = StreamController<double>.broadcast();
      addTearDown(headings.close);
      final services = await testServices(
        tester,
        headings: headings.stream,
        prefs: {'language': 'en', 'onboarded': true, 'place': _algiers},
      );
      final qibla = services.prayer.qibla(
        services.settings.place!,
        services.now(),
      );
      await pumpApp(
        tester,
        services,
        home: const MuslimnStack(label: 'Qibla', root: QiblaScreen()),
      );
      expect(find.textContaining('No compass sensor'), findsOneWidget);

      headings.add(0);
      await settle(tester);
      expect(find.text('Turn until the Kaaba points up.'), findsOneWidget);
      expect(find.text('You face the qibla'), findsNothing);

      headings.add(qibla.magneticBearing);
      await settle(tester);
      expect(find.text('You face the qibla'), findsOneWidget);

      headings.add(qibla.magneticBearing + 20);
      await settle(tester);
      expect(find.text('You face the qibla'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('arriving at the qibla gives one firm tap, leaving and returning another', (
    tester,
  ) async {
    usePhone(tester);
    await loadFonts(tester);
    final taps = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') taps.add('${call.arguments}');
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final headings = StreamController<double>.broadcast();
    addTearDown(headings.close);
    final services = await testServices(
      tester,
      headings: headings.stream,
      prefs: {'language': 'en', 'onboarded': true, 'place': _algiers},
    );
    final q = services
        .prayer
        .qibla(services.settings.place!, services.now())
        .magneticBearing;
    await pumpApp(
      tester,
      services,
      home: const MuslimnStack(label: 'Qibla', root: QiblaScreen()),
    );
    headings.add((q + 90) % 360);
    await settle(tester);
    taps.clear();
    for (var step = 80; step >= 0; step -= 4) {
      headings.add((q + step) % 360);
      await tester.pump(const Duration(milliseconds: 40));
    }
    await settle(tester);
    expect(find.text('You face the qibla'), findsOneWidget);
    expect(taps.where((t) => t.contains('heavyImpact')), hasLength(1));
    expect(taps.where((t) => t.contains('selectionClick')), isNotEmpty);
    headings.add((q + 40) % 360);
    await settle(tester);
    taps.clear();
    headings.add(q);
    await settle(tester);
    expect(taps.where((t) => t.contains('heavyImpact')), hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  group('headingFromQuaternion', () {
    double deg(double d) => d * math.pi / 180;
    // Rotation about the vertical (z) axis by [a] degrees counter-clockwise seen from above.
    double h(double a) =>
        headingFromQuaternion(math.cos(deg(a) / 2), 0, 0, math.sin(deg(a) / 2));

    test('flat: top of the phone is the heading, clockwise from north', () {
      expect(h(0), closeTo(0, 1e-6));
      expect(h(-90), closeTo(90, 1e-6)); // turned clockwise to face east
      expect(h(90), closeTo(270, 1e-6));
      expect(h(180), closeTo(180, 1e-6));
    });

    test('upright (phone standing, camera facing north) still reads north', () {
      // Tilt the top of the phone up by 90 degrees about the east axis.
      final half = deg(90) / 2;
      expect(
        headingFromQuaternion(math.cos(half), math.sin(half), 0, 0),
        closeTo(0, 1e-6),
      );
    });

    test('upright and facing east reads east, with no jump at 45 degrees of tilt', () {
      double at(double tilt) {
        // Face east (z rotation -90) then tilt about the phone's own x axis.
        final qz = [math.cos(deg(-45)), 0.0, 0.0, math.sin(deg(-45))];
        final qx = [math.cos(deg(tilt) / 2), math.sin(deg(tilt) / 2), 0.0, 0.0];
        // q = qz * qx
        final w = qz[0] * qx[0] - qz[1] * qx[1] - qz[2] * qx[2] - qz[3] * qx[3];
        final x = qz[0] * qx[1] + qz[1] * qx[0] + qz[2] * qx[3] - qz[3] * qx[2];
        final y = qz[0] * qx[2] - qz[1] * qx[3] + qz[2] * qx[0] + qz[3] * qx[1];
        final z = qz[0] * qx[3] + qz[1] * qx[2] - qz[2] * qx[1] + qz[3] * qx[0];
        return headingFromQuaternion(w, x, y, z);
      }

      for (final tilt in [0.0, 30.0, 44.0, 46.0, 60.0, 90.0]) {
        expect(at(tilt), closeTo(90, 0.5), reason: 'tilt $tilt');
      }
    });
  });
}
