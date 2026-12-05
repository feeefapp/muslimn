// Level 23: the opt-in AI summary on the Ask screen (docs/ai.md, G3/G4b): the request the backend
// gets, the checks a model answer must pass, and what the screen shows for each outcome.
// Run: flutter test test/screenshots/level23_test.dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslimn/src/data/ai_answer.dart';
import 'package:muslimn/src/app/services.dart';
import 'package:muslimn/src/data/ask_service.dart';
import 'package:muslimn/src/features/library/ask_screen.dart';

import '../support/harness.dart';

Passage _p(String ref, [String text = 'x']) => Passage(
  kind: PassageKind.quran,
  ref: ref,
  text: text,
  spans: const [],
  surah: 1,
  ayah: 1,
);

class _Fake implements AiAnswerClient {
  _Fake(this.reply);
  final Object reply; // a String answer or an AiAnswerException to throw
  int calls = 0;
  @override
  bool get available => true;
  @override
  Future<String> answer(
    String question,
    List<Passage> passages, {
    required String language,
  }) async {
    calls++;
    final r = reply;
    if (r is AiAnswerException) throw r;
    return r as String;
  }
}

AskService _service(Services s, AiAnswerClient c) => AskService(
  quran: s.quran,
  editions: s.editions,
  hadith: s.hadith,
  answers: c,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the request carries the question and at most six capped passages', () {
    final http = HttpAiAnswers(token: () async => 't');
    final body = http.body('  What is sabr? ', [
      for (var i = 1; i <= 9; i++) _p('quran:2:$i', 'y' * 2000),
    ], 'de');
    expect(body['question'], 'What is sabr?');
    expect(body['lang'], 'en');
    final passages = body['passages']! as List;
    expect(passages, hasLength(6));
    expect((passages.first as Map)['text'], hasLength(1200));
    expect(body.keys.toSet(), {'question', 'lang', 'passages'});
    expect(http.body('q', [_p('quran:1:1')], 'fr')['lang'], 'fr');
    expect(http.body('q', [_p('quran:1:1')], 'ar')['lang'], 'ar');
  });

  test('no token means unauthorized, without touching the network', () async {
    final http = HttpAiAnswers(token: () async => null);
    await expectLater(
      http.answer('q', [_p('quran:1:1')], language: 'en'),
      throwsA(
        isA<AiAnswerException>().having((e) => e.code, 'code', 'unauthorized'),
      ),
    );
  });

  testWidgets('a model answer is kept only when it passes the checks', (
    tester,
  ) async {
    final s = await testServices(tester);
    final given = [_p('quran:2:153'), _p('hadith-muslim:7')];
    Future<AiOutcome> run(Object reply) => _service(
      s,
      _Fake(reply),
    ).answerWithModel('What is patience?', given, language: 'en');

    final ok = await run('Allah is with the patient [quran:2:153].');
    expect(ok.status, AiStatus.ok);
    expect(ok.text, contains('[quran:2:153]'));

    final made = await run('See [quran:99:1].');
    expect(made.status, AiStatus.unverified);
    expect(made.text, isNull);
    expect(made.problems.single, contains('quran:99:1'));

    expect((await run('Patience is good.')).status, AiStatus.unverified);
    expect(
      (await run('It is haram [quran:2:153].')).status,
      AiStatus.unverified,
    );
    expect(
      (await run(const AiAnswerException('user_daily_limit', 429))).status,
      AiStatus.limit,
    );
    expect(
      (await run(const AiAnswerException('network'))).status,
      AiStatus.failed,
    );
    expect(
      (await _service(
        s,
        _Fake('x'),
      ).answerWithModel('q', [], language: 'en')).status,
      AiStatus.failed,
    );
  });

  testWidgets(
    'the screen shows the button only with a model, then the answer',
    (tester) async {
      usePhone(tester);
      final plain = await testServices(tester);
      await pumpApp(tester, plain, home: const AskScreen());
      await tester.enterText(find.byType(EditableText), 'patience');
      await settle(tester);
      expect(find.text('Summarise with AI'), findsNothing);

      // The answer must cite a retrieved passage, so cite what the packs return for the question.
      final first = plain.ask
          .retrieve('patience', language: 'en')
          .passages
          .first;
      final model = _Fake('Allah is with the patient [${first.ref}].');
      final withModel = await testServices(tester, answers: model);
      await pumpApp(tester, withModel, home: const AskScreen());
      await tester.enterText(find.byType(EditableText), 'patience');
      await settle(tester);
      expect(find.text('Summarise with AI'), findsOneWidget);
      await tester.tap(find.text('Summarise with AI'));
      await settle(tester);
      expect(model.calls, 1);
      expect(find.textContaining('Allah is with the patient'), findsOneWidget);
      expect(find.textContaining('only rephrases'), findsOneWidget);

      // A different question hides the answer.
      await tester.enterText(find.byType(EditableText), 'mercy');
      await settle(tester);
      expect(find.textContaining('Allah is with the patient'), findsNothing);
    },
  );
}
