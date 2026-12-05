import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/tajweed_repository.dart';
import '../../ui/format.dart';
import '../../ui/theme.dart';

/// The colour of a tajweed family, readable on the page of this brightness.
Color tajweedColor(TajweedGroup group, {required bool dark}) =>
    Color(switch (group) {
      TajweedGroup.madd => dark ? 0xFFFF8A80 : 0xFFC62828,
      TajweedGroup.ghunnah => dark ? 0xFF81C784 : 0xFF2E7D32,
      TajweedGroup.idghaam => dark ? 0xFF4DD0E1 : 0xFF00838F,
      TajweedGroup.ikhfa => dark ? 0xFFFFB74D : 0xFFE65100,
      TajweedGroup.iqlab => dark ? 0xFFCE93D8 : 0xFF7B1FA2,
      TajweedGroup.qalqalah => dark ? 0xFF64B5F6 : 0xFF1565C0,
      TajweedGroup.silent => dark ? 0xFF8A93A6 : 0xFF98A0B3,
    });

/// [text] cut into spans coloured by [marks]. Where marks overlap, the later family in
/// [TajweedGroup] wins and "not pronounced" always loses, so a rule on a letter is never hidden by
/// a silent-letter mark. Every span carries [recognizer], so a tap on any part opens the ayah.
List<TextSpan> tajweedSpans(
  String text,
  List<TajweedMark> marks, {
  required bool dark,
  GestureRecognizer? recognizer,
}) {
  if (marks.isEmpty) return [TextSpan(text: text, recognizer: recognizer)];
  final at = List<TajweedGroup?>.filled(text.length, null);
  final ordered = [...marks]
    ..sort((a, b) {
      final rank = (a.group == TajweedGroup.silent ? 0 : 1).compareTo(
        b.group == TajweedGroup.silent ? 0 : 1,
      );
      return rank != 0 ? rank : a.start.compareTo(b.start);
    });
  for (final m in ordered) {
    for (
      var i = m.start.clamp(0, text.length);
      i < m.end.clamp(0, text.length);
      i++
    ) {
      at[i] = m.group;
    }
  }
  final spans = <TextSpan>[];
  var from = 0;
  for (var i = 1; i <= text.length; i++) {
    if (i == text.length || at[i] != at[from]) {
      final group = at[from];
      spans.add(
        TextSpan(
          text: text.substring(from, i),
          recognizer: recognizer,
          style: group == null
              ? null
              : TextStyle(color: tajweedColor(group, dark: dark)),
        ),
      );
      from = i;
    }
  }
  return spans;
}

/// The sheet behind the reader's colour button: the switch and what each colour means.
Future<void> showTajweedSheet(BuildContext context) {
  final l10n = context.l10n;
  return ui.showSheet<void>(
    context,
    builder: (_) => ui.Sheet(
      label: l10n.tajweedTitle,
      title: Text(l10n.tajweedTitle),
      detents: const [ui.SheetDetent.fit],
      child: const _TajweedPanel(),
    ),
  );
}

class _TajweedPanel extends StatelessWidget {
  const _TajweedPanel();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = context.services.settings;
    final dark = context.colors.isDark;
    final rows = <(TajweedGroup, String, String)>[
      (TajweedGroup.madd, l10n.tajweedMadd, l10n.tajweedMaddHint),
      (TajweedGroup.ghunnah, l10n.tajweedGhunnah, l10n.tajweedGhunnahHint),
      (TajweedGroup.idghaam, l10n.tajweedIdghaam, l10n.tajweedIdghaamHint),
      (TajweedGroup.ikhfa, l10n.tajweedIkhfa, l10n.tajweedIkhfaHint),
      (TajweedGroup.iqlab, l10n.tajweedIqlab, l10n.tajweedIqlabHint),
      (TajweedGroup.qalqalah, l10n.tajweedQalqalah, l10n.tajweedQalqalahHint),
      (TajweedGroup.silent, l10n.tajweedSilent, l10n.tajweedSilentHint),
    ];
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          ui.ListSection(
            children: [
              ui.ListRow(
                title: Text(l10n.tajweedShow),
                trailing: ui.SlideSwitch(
                  label: l10n.tajweedShow,
                  checked: settings.tajweed,
                  onCheckedChange: settings.setTajweed,
                ),
              ),
              for (final (group, name, hint) in rows)
                ui.ListRow(
                  leading: SizedBox(
                    width: 18,
                    height: 18,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: tajweedColor(group, dark: dark),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  title: Text(name),
                  subtitle: Text(hint),
                  subtitleWrap: true,
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(l10n.tajweedNote, style: context.type.caption),
          ),
        ],
      ),
    );
  }
}
