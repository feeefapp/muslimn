import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/adhkar_repository.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import 'hadith_screens.dart';

/// One group of adhkar, each with a counter: tap to count down, a light haptic on every tap and a
/// firmer one when the count is reached. Counts live only while the page is open.
class AdhkarSectionScreen extends StatefulWidget {
  const AdhkarSectionScreen({required this.section, super.key});

  final AdhkarSection section;

  @override
  State<AdhkarSectionScreen> createState() => _AdhkarSectionScreenState();
}

class _AdhkarSectionScreenState extends State<AdhkarSectionScreen> {
  final Map<String, int> _left = {};

  void _tap(AdhkarItem item) {
    final left = _left[item.id] ?? item.count;
    if (left <= 0) return;
    setState(() => _left[item.id] = left - 1);
    if (left - 1 == 0) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final services = context.services;
    final language = context.languageCode;
    final items = services.adhkar.items(widget.section.id);
    return MuslimnPage(
      title: widget.section.title.of(language),
      trailing: ui.ToolbarGroup(
        label: l10n.adhkarReset,
        children: [
          ui.IconButton(
            variant: ui.ButtonVariant.text,
            appearance: ui.ButtonAppearance.toolbar,
            ariaLabel: l10n.adhkarReset,
            icon: const Icon(DeenIcons.repeat),
            onClick: () => setState(_left.clear),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          for (final item in items)
            _AdhkarCard(
              item: item,
              language: language,
              left: _left[item.id] ?? item.count,
              onTap: () => _tap(item),
            ),
        ],
      ),
    );
  }
}

class _AdhkarCard extends StatelessWidget {
  const _AdhkarCard({
    required this.item,
    required this.language,
    required this.left,
    required this.onTap,
  });

  final AdhkarItem item;
  final String language;
  final int left;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final services = context.services;
    final c = context.colors;
    final type = context.type;
    final sizes = ui.ThemeProvider.of(context).sizes;
    final done = left == 0;
    final quran = item.quran;
    String source;
    VoidCallback? openSource;
    if (quran != null) {
      final surah = services.quran.surah(quran[0]);
      final range = quran[1] == quran[2]
          ? '${quran[1]}'
          : '${quran[1]}-${quran[2]}';
      source = '${l10n.adhkarSourceQuran} · ${context.surahName(surah)} $range';
    } else {
      final collection = services.hadith.collection(item.sourcePack ?? '');
      source = collection == null
          ? ''
          : '${collection.name(language)} · ${l10n.hadithNumber('${item.sourceNumber}')}';
      if (collection != null) {
        openSource = () => context.push(
          HadithDetailScreen(
            pack: item.sourcePack!,
            number: item.sourceNumber!,
          ),
        );
      }
    }
    final note = item.note?.of(language);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: c.soft,
        shape: ui.SuperellipseBorder(radius: sizes.radiusControl),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(
              item.title.of(language),
              style: type.title.copyWith(fontSize: 16),
            ),
            Text(
              services.adhkar.arabic(item),
              textDirection: TextDirection.rtl,
              style: type
                  .quran(0, c.ink)
                  .copyWith(fontSize: 24, height: 1.9, letterSpacing: 0),
            ),
            if (note != null) Text(note, style: type.caption),
            if (source.isNotEmpty)
              GestureDetector(
                onTap: openSource,
                child: Text(
                  context.muslimn.digits(source),
                  style: type.caption.copyWith(
                    color: openSource == null ? c.muted : c.primary,
                  ),
                ),
              ),
            ui.Button(
              variant: done ? ui.ButtonVariant.tonal : ui.ButtonVariant.filled,
              disabled: done,
              onClick: onTap,
              children: [
                if (done) const Icon(DeenIcons.checkCircle),
                Text(
                  done
                      ? l10n.adhkarDone
                      : context.muslimn.digits(
                          item.count == 1
                              ? l10n.adhkarTapHint
                              : '$left / ${item.count}',
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
