import 'ai_answer.dart';
import 'edition_repository.dart';
import 'hadith_repository.dart';
import 'quran_repository.dart';

/// What a passage is.
enum PassageKind { quran, translation, tafsir, hadith }

/// One cited piece of text the question matched. [ref] is the reference the AI must cite and the
/// checker verifies: `quran:2:255`, `edition:tr-en-saheeh:2:255`, `hadith-bukhari:1`.
class Passage {
  const Passage({
    required this.kind,
    required this.ref,
    required this.text,
    required this.spans,
    this.surah,
    this.ayah,
    this.pack,
    this.number,
  });

  final PassageKind kind;
  final String ref;
  final String text;
  final List<(int, int)> spans;

  /// Quran, translation and tafsir: where to open the reader.
  final int? surah;
  final int? ayah;

  /// Hadith (and editions): the pack and the hadith number.
  final String? pack;
  final int? number;
}

/// The result of looking a question up in the packs.
class AskResult {
  const AskResult({required this.passages, required this.wantsRuling});

  final List<Passage> passages;

  /// The question asks whether something is permitted or forbidden. Muslimn gives no rulings: it
  /// shows what the sources say and sends the person to a scholar.
  final bool wantsRuling;
}

/// Looks a question up in the Quran, the translations, the tafsir and the hadith, on the device.
/// It never invents text: every passage is read from a pack. A model, when one is attached, may
/// only rephrase these passages, through the backend that owns the prompt (see [answerWithModel]).
class AskService {
  AskService({
    required this.quran,
    required this.editions,
    required this.hadith,
    this.answers = const NoAiAnswers(),
  });

  /// The model that may rephrase retrieved passages; none in builds without Feeef sign-in.
  final AiAnswerClient answers;

  final QuranRepository quran;
  final EditionRepository editions;
  final HadithRepository hadith;

  static final _arabic = RegExp('[؀-ۿ]');

  static final _ruling = RegExp(
    r'\b(halal|haram|permissible|impermissible|allowed|forbidden|prohibited|fatwa|ruling|sinful|'
    r'permis|interdit|licite|illicite|autoris[ée]|p[ée]ch[ée]|jugement)\b|'
    'حلال|حرام|يجوز|جائز|يحل|فتوى|حكم|ما حكم|هل يجوز',
    caseSensitive: false,
  );

  /// Whether [question] asks for a ruling (halal or haram, permitted or not).
  static bool asksForRuling(String question) => _ruling.hasMatch(question);

  AskResult retrieve(String question, {required String language}) {
    final q = question.trim();
    if (q.isEmpty) return const AskResult(passages: [], wantsRuling: false);
    final passages = <Passage>[];
    if (_arabic.hasMatch(q)) {
      for (final h in quran.search(q, limit: 5)) {
        final a = h.ayah;
        passages.add(
          Passage(
            kind: PassageKind.quran,
            ref: 'quran:${a.surah}:${a.number}',
            text: a.text,
            spans: h.spans,
            surah: a.surah,
            ayah: a.number,
          ),
        );
      }
      for (final e in editions.available(EditionKind.tafsir)) {
        for (final h in editions.search(e.id, q, limit: 2)) {
          passages.add(_editionPassage(PassageKind.tafsir, e.id, h));
        }
      }
      for (final c in hadith.available()) {
        for (final h in hadith.search(c.id, q, limit: 2)) {
          passages.add(
            Passage(
              kind: PassageKind.hadith,
              ref: '${c.id}:${h.entry.number}',
              text: h.entry.text,
              spans: h.spans,
              pack: c.id,
              number: h.entry.number,
            ),
          );
        }
      }
    } else {
      final id =
          editions.defaultTranslationFor(language) ??
          editions.defaultTranslationFor('en');
      if (id != null && editions.edition(id) != null) {
        for (final h in editions.search(id, q, limit: 6)) {
          passages.add(_editionPassage(PassageKind.translation, id, h));
        }
      }
    }
    return AskResult(passages: passages, wantsRuling: asksForRuling(q));
  }

  /// Asks the model to rephrase [passages] and keeps its answer only if it passes
  /// [checkCitations]: every citation is a retrieved passage, there is at least one, and no ruling
  /// language. A failed check returns no text, so the screen falls back to the passages alone.
  Future<AiOutcome> answerWithModel(
    String question,
    List<Passage> passages, {
    required String language,
  }) async {
    if (passages.isEmpty) return const AiOutcome(AiStatus.failed);
    final String text;
    try {
      text = await answers.answer(question, passages, language: language);
    } on AiAnswerException catch (e) {
      return AiOutcome(
        e.code == 'user_daily_limit' || e.code == 'busy'
            ? AiStatus.limit
            : AiStatus.failed,
      );
    }
    final used = passages.take(6).toList();
    final problems = checkCitations(text, used);
    if (problems.isNotEmpty) {
      return AiOutcome(AiStatus.unverified, problems: problems);
    }
    return AiOutcome(AiStatus.ok, text: text);
  }

  Passage _editionPassage(PassageKind kind, String pack, EditionHit h) =>
      Passage(
        kind: kind,
        ref: 'edition:$pack:${h.entry.surah}:${h.entry.firstAyah}',
        text: h.entry.text,
        spans: h.spans,
        surah: h.entry.surah,
        ayah: h.entry.firstAyah,
        pack: pack,
      );

  static final _citation = RegExp(r'\[([a-z0-9\-]+(?::[a-z0-9\-]+)+)\]');

  /// Problems with a model's [answer] against the passages it was given; empty means it passes.
  /// Every citation must be one of the retrieved references (a reference the model made up, or
  /// one it was not given, fails), and an answer must cite at least one passage unless it says the
  /// passages do not answer ([abstained]).
  static List<String> checkCitations(
    String answer,
    List<Passage> passages, {
    bool abstained = false,
  }) {
    final allowed = {for (final p in passages) p.ref};
    final cited = [for (final m in _citation.allMatches(answer)) m.group(1)!];
    final problems = <String>[];
    for (final c in cited) {
      if (!allowed.contains(c)) {
        problems.add('cites $c, which was not retrieved');
      }
    }
    if (cited.isEmpty && !abstained) problems.add('cites nothing');
    if (asksForRuling(answer) && !abstained) {
      problems.add('uses ruling language');
    }
    return problems;
  }
}
