import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/ai_answer.dart';
import '../../data/ask_service.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import '../quran/reader_screen.dart';
import 'hadith_screens.dart';

/// "Ask the sources": one question, answered with the passages of the Quran, the translation, the
/// tafsir and the hadith that match, each word for word with its reference, and a tap opens it.
/// Nothing is generated here; a question that asks for a ruling gets a notice that points to a
/// scholar next to what the sources say.
class AskScreen extends StatefulWidget {
  const AskScreen({super.key});

  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> {
  final _controller = TextEditingController();

  // The model answer belongs to the question it was asked for: typing again hides it.
  String? _aiQuery;
  bool _aiBusy = false;
  AiOutcome? _ai;

  Future<void> _summarise(String query, List<Passage> passages) async {
    final ask = context.services.ask;
    final language = context.languageCode;
    setState(() {
      _aiQuery = query;
      _aiBusy = true;
      _ai = null;
    });
    final outcome = await ask.answerWithModel(
      query,
      passages,
      language: language,
    );
    if (!mounted || _aiQuery != query) return;
    setState(() {
      _aiBusy = false;
      _ai = outcome;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final type = context.type;
    return MuslimnPage(
      title: l10n.askTitle,
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final query = _controller.text.trim();
          final result = query.isEmpty
              ? null
              : context.services.ask.retrieve(
                  query,
                  language: context.languageCode,
                );
          final latin = query.isNotEmpty && !RegExp('[؀-ۿ]').hasMatch(query);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              ui.TextField(
                variant: ui.ControlVariant.tonal,
                controller: _controller,
                placeholder: l10n.askHint,
                ariaLabel: l10n.askTitle,
                autofocus: true,
                textInputAction: TextInputAction.search,
                leadingIcon: const Icon(DeenIcons.sparkle),
                trailing: query.isEmpty
                    ? null
                    : ui.IconButton(
                        variant: ui.ButtonVariant.text,
                        controlSize: ui.ControlSize.small,
                        ariaLabel: l10n.clear,
                        icon: const Icon(DeenIcons.x),
                        onClick: _controller.clear,
                      ),
              ),
              if (result == null)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l10n.askEmpty,
                    textAlign: TextAlign.center,
                    style: type.body.copyWith(color: c.muted),
                  ),
                )
              else ...[
                if (result.wantsRuling)
                  ui.Notice(
                    icon: const Icon(DeenIcons.info, size: 16),
                    child: Text(l10n.askRulingNotice, style: type.bodySmall),
                  ),
                if (result.passages.isNotEmpty &&
                    context.services.ask.answers.available)
                  _AiAnswer(
                    busy: _aiBusy && _aiQuery == query,
                    outcome: _aiQuery == query ? _ai : null,
                    onSummarise: () => _summarise(query, result.passages),
                  ),
                if (result.passages.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      l10n.askNone,
                      textAlign: TextAlign.center,
                      style: type.body.copyWith(color: c.muted),
                    ),
                  )
                else
                  for (final kind in PassageKind.values)
                    if (result.passages.any((p) => p.kind == kind))
                      ui.ListSection(
                        header: Text(_kindName(context, kind)),
                        children: [
                          for (final p in result.passages.where(
                            (p) => p.kind == kind,
                          ))
                            _PassageRow(passage: p),
                        ],
                      ),
                if (latin) Text(l10n.askLatinNote, style: type.caption),
              ],
              SizedBox(height: MediaQuery.viewInsetsOf(context).bottom),
            ],
          );
        },
      ),
    );
  }

  String _kindName(BuildContext context, PassageKind kind) {
    final l10n = context.l10n;
    return switch (kind) {
      PassageKind.quran => l10n.askQuran,
      PassageKind.translation => l10n.askTranslation,
      PassageKind.tafsir => l10n.askTafsir,
      PassageKind.hadith => l10n.askHadith,
    };
  }
}

class _PassageRow extends StatelessWidget {
  const _PassageRow({required this.passage});

  final Passage passage;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    final services = context.services;
    final language = context.languageCode;
    final p = passage;
    final arabic = p.kind != PassageKind.translation;
    String title;
    VoidCallback onClick;
    if (p.kind == PassageKind.hadith) {
      final collection = services.hadith.collection(p.pack!);
      title =
          '${collection?.name(language) ?? p.pack} · ${context.l10n.hadithNumber('${p.number}')}';
      onClick = () =>
          context.push(HadithDetailScreen(pack: p.pack!, number: p.number!));
    } else {
      final surah = services.quran.surah(p.surah!);
      title = '${context.surahName(surah)} ${p.ayah}';
      onClick = () => context.push(
        ReaderScreen(surah: p.surah!, initialAyah: p.ayah, highlight: true),
      );
    }
    final mark = c.primary.withValues(alpha: c.isDark ? 0.42 : 0.55);
    final base = arabic
        ? type
              .quran(0, c.ink)
              .copyWith(fontSize: 20, height: 1.9, letterSpacing: 0)
        : type.body;
    return ui.ListRow(
      title: Text(context.muslimn.digits(title)),
      subtitleWrap: true,
      subtitle: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text.rich(
          highlighted(p.text, p.spans, base, mark),
          textDirection: arabic ? TextDirection.rtl : null,
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      chevron: true,
      onClick: onClick,
    );
  }
}

/// The opt-in model summary: a button, then the checked answer or why there is none.
class _AiAnswer extends StatelessWidget {
  const _AiAnswer({
    required this.busy,
    required this.outcome,
    required this.onSummarise,
  });

  final bool busy;
  final AiOutcome? outcome;
  final VoidCallback onSummarise;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final type = context.type;
    final o = outcome;
    if (busy) {
      return Text(
        l10n.askAiWorking,
        style: type.bodySmall.copyWith(color: c.muted),
      );
    }
    if (o == null) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: ui.Button(
          variant: ui.ButtonVariant.tonal,
          controlSize: ui.ControlSize.small,
          onClick: onSummarise,
          children: [
            const Icon(DeenIcons.sparkle, size: 16),
            Text(l10n.askAiButton),
          ],
        ),
      );
    }
    if (o.status == AiStatus.ok) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text(o.text!, style: type.body),
          Text(l10n.askAiLabel, style: type.caption.copyWith(color: c.muted)),
        ],
      );
    }
    return ui.Notice(
      icon: const Icon(DeenIcons.info, size: 16),
      child: Text(switch (o.status) {
        AiStatus.unverified => l10n.askAiUnverified,
        AiStatus.limit => l10n.askAiLimit,
        _ => l10n.askAiFailed,
      }, style: type.bodySmall),
    );
  }
}
