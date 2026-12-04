// What Muslimn adds to launch before the first screen: opening the core, installing or opening the
// base pack, loading the city list and the settings. Against the real bridge and the real pack.
//
// The bound is loose on purpose (it must hold on a slow CI runner with the unoptimized bridge): it
// catches a gross regression, it is not the measurement. For numbers, build the bridge with
// `cargo build -p muslimn-bridge --release --features dev-key`, point `MUSLIMN_BRIDGE_LIB` at it and run
// this file; it prints the timings. Phone numbers still need a phone (docs/performance.md).
import 'dart:io';

import 'package:muslimn/src/app/bootstrap.dart';
import 'package:muslimn/src/audio/audio_backend.dart';
import 'package:muslimn/src/engine/engine.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';

Future<Duration> _bootstrap(Directory dir) async {
  final watch = Stopwatch()..start();
  await Bootstrap.run(
    supportDir: dir,
    engine: FfiEngine.open(),
    bundle: rootBundle,
    trust: const TrustConfig(developmentKey: true),
    prefs: await SharedPreferences.getInstance(),
    scheduler: FakeScheduler(),
    audio: const SilentBackend(),
  );
  return watch.elapsed;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('first launch installs the pack, later launches only open it', () async {
    SharedPreferences.setMockInitialValues({'onboarded': true});
    final dir = await Directory.systemTemp.createTemp('muslimn_startup_');
    addTearDown(() => dir.delete(recursive: true));

    final first = await _bootstrap(dir);
    final warm = <Duration>[];
    for (var i = 0; i < 5; i++) {
      warm.add(await _bootstrap(dir));
    }
    warm.sort();
    final median = warm[warm.length ~/ 2];

    // ignore: avoid_print
    print(
      'bootstrap: first launch ${first.inMilliseconds} ms, '
      'later launches median ${median.inMilliseconds} ms '
      '(min ${warm.first.inMilliseconds}, max ${warm.last.inMilliseconds})',
    );
    expect(first, lessThan(const Duration(seconds: 10)));
    expect(median, lessThan(const Duration(seconds: 2)));
  });
}
