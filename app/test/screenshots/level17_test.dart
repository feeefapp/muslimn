// Level 17: ask the sources: retrieval, the ruling guard, the prompt and the citation checker
// (docs/plan.md workstream G). Run: flutter test test/screenshots/level17_test.dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslimn/src/data/ask_service.dart';
import 'package:muslimn/src/features/library/ask_screen.dart';
import 'package:muslimn/src/ui/kit.dart';

import '../support/harness.dart';

const _algiers =
    '{"id":2507480,"en":"Algiers","fr":"Alger","ar":"الجزائر","lat":36.7323,"lon":3.0875,"country":"DZ","tz":"Africa/Algiers","population":2364230}';

Passage _p(String ref) => Passage(
  kind: PassageKind.quran,
  ref: ref,
  text: 'x',
  spans: const [],
  surah: 1,
  ayah: 1,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('retrieval reads real passages from the packs', (tester) async {
    usePhone(tester);
    final ask = (await testServices(tester)).ask;

    final ar = ask.retrieve('الرحمة', language: 'ar');
    expect(ar.wantsRuling, isFalse);
    final kinds = ar.passages.map((p) => p.kind).toSet();
    expect(kinds, containsAll([PassageKind.quran, PassageKind.tafsir, PassageKind.hadith]));
    for (final p in ar.passages) {
      expect(p.text.trim(), isNotEmpty);
      expect(p.ref, matches(RegExp(r'^(quran|edition:[a-z0-9-]+|hadith-[a-z]+):')));
    }
    expect(ar.passages.where((p) => p.kind == PassageKind.hadith).first.pack, startsWith('hadith-'));

    final en = ask.retrieve('mercy', language: 'en');
    expect(en.passages, isNotEmpty);
    expect(en.passages.every((p) => p.kind == PassageKind.translation), isTrue);
    expect(en.passages.first.ref, startsWith('edition:tr-en-saheeh:'));
    final fr = ask.retrieve('miséricorde', language: 'fr');
    expect(fr.passages.first.ref, startsWith('edition:tr-fr-hamidullah:'));
    // Arabic-language app, Latin question: falls back to the English translation.
    expect(
      ask.retrieve('patience', language: 'ar').passages.first.ref,
      startsWith('edition:tr-en-saheeh:'),
    );
    expect(ask.retrieve('   ', language: 'en').passages, isEmpty);
  });

  testWidgets('questions that ask for a ruling are flagged in three languages', (tester) async {
    for (final q in [
      'Is music haram?',
      'is it permissible to combine prayers',
      'Est-ce permis de jeûner ?',
      'ce comportement est-il interdit',
      'هل يجوز الجمع بين الصلاتين',
      'ما حكم الموسيقى',
    ]) {
      expect(AskService.asksForRuling(q), isTrue, reason: q);
    }
    for (final q in ['What is patience?', 'Que dit le Coran sur la patience', 'الصبر', 'mercy']) {
      expect(AskService.asksForRuling(q), isFalse, reason: q);
    }
  });

  test('the citation checker rejects what it must', () {
    final given = [_p('quran:2:153'), _p('hadith-muslim:7')];
    List<String> check(String a, {bool abstained = false}) =>
        AskService.checkCitations(a, given, abstained: abstained);

    expect(check('Allah is with the patient [quran:2:153].'), isEmpty);
    expect(check('Both [quran:2:153] and [hadith-muslim:7] say so.'), isEmpty);
    // A made-up reference, a real one that was not retrieved, and no citation at all.
    expect(check('See [quran:2:999].'), isNotEmpty);
    expect(check('See [quran:2:255].'), isNotEmpty);
    expect(check('Patience is good.'), contains('cites nothing'));
    // One good citation does not excuse a bad one.
    expect(check('[quran:2:153] and [hadith-bukhari:1]'), hasLength(1));
    // Ruling language is refused unless the answer abstains from ruling.
    expect(check('It is haram [quran:2:153].'), contains('uses ruling language'));
    // Saying the passages do not answer is allowed without a citation.
    expect(check('The passages do not answer this.', abstained: true), isEmpty);
    // Things that look like citations but are not references are ignored.
    expect(check('[quran:2:153] costs [1] and [x].'), isEmpty);
  });

  testWidgets('the screen shows passages, and a notice for a ruling question', (tester) async {
    usePhone(tester);
    tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await loadFonts(tester);
    final services = await testServices(
      tester,
      prefs: {'language': 'en', 'theme': 'light', 'onboarded': true, 'place': _algiers},
    );
    await pumpApp(
      tester,
      services,
      home: const MuslimnStack(label: 'Library', root: AskScreen()),
    );
    expect(find.textContaining('word for word'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'Is it haram to be patient');
    await settle(tester);
    expect(find.textContaining('gives no rulings'), findsOneWidget);
    await shot(tester, '66-ask-ruling-en');
    await tester.enterText(find.byType(EditableText), 'patience');
    await settle(tester);
    expect(find.textContaining('gives no rulings'), findsNothing);
    expect(find.text('Translation'), findsOneWidget);
    expect(find.textContaining('Hadith are searched in Arabic only'), findsOneWidget);
    await shot(tester, '67-ask-results-en');
    await tester.pumpWidget(const SizedBox());
  });
}
