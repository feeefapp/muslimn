// A wide window (desktop, tablet): the app keeps phone proportions, centred.
// Run: flutter test test/screenshots/level6_test.dart
import 'package:muslimn/src/features/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

const _algiers =
    '{"id":2507480,"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('today in a wide window, english, light', (tester) async {
    usePhone(tester, width: 1000, height: 760);
    await loadFonts(tester);
    final services = await testServices(
      tester,
      prefs: {
        'language': 'en',
        'theme': 'light',
        'onboarded': true,
        'place': _algiers,
      },
    );
    await pumpApp(tester, services, home: const MuslimnShell());
    await shot(tester, '15-wide-today-en-light');
    await tester.pumpWidget(const SizedBox());
  });
}
