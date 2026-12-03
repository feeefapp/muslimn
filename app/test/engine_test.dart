import 'package:muslimn/src/engine/engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FfiEngine engine;
  setUpAll(() => engine = FfiEngine.open());

  test('qibla for Algiers matches the reference', () {
    final q = engine.call('qibla.compute', {
      'latitude': 36.7538,
      'longitude': 3.0588,
      'date': '2026-12-02',
    }) as Map;
    expect(q['bearing_deg'] as double, closeTo(105.4102, 1e-3));
  });

  test('errors come back as exceptions with a stable code', () {
    expect(
      () => engine.call('quran.surahs', {'pack': 'absent'}),
      throwsA(isA<EngineException>().having((e) => e.code, 'code', 'no_pack')),
    );
  });
}
