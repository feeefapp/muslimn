import 'dart:async';

import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/models.dart';
import '../../ui/format.dart';
import '../../ui/theme.dart';
import 'editions_ui.dart';

/// "Al-Baqarah 2:255": the surah's name in the app language, then surah and ayah numbers.
String ayahReference(BuildContext context, Ayah ayah) {
  final surah = context.services.quran.surah(ayah.surah);
  final muslimn = context.muslimn;
  return '${context.surahName(surah)} ${muslimn.number(ayah.surah)}:${muslimn.number(ayah.number)}';
}

/// Shows an ayah's actions: copy, copy with reference, bookmark, and where it sits in the Quran.
/// The actions float over the bottom so a long ayah scrolls under them.
Future<void> showAyahSheet(BuildContext context, Ayah ayah) =>
    ui.showSheet<void>(
      context,
      builder: (context) {
        final reference = ayahReference(context, ayah);
        return ui.Sheet(
          label: reference,
          title: Text(reference),
          detents: const [ui.SheetDetent.fit],
          dock: ui.PresentationDock(
            children: [_AyahActions(ayah: ayah, reference: reference)],
          ),
          child: AyahSheet(ayah: ayah),
        );
      },
    );

/// The body of the ayah sheet: where the ayah sits, the ayah in the reader's size, and its sajdah
/// note if it has one.
class AyahSheet extends StatelessWidget {
  const AyahSheet({required this.ayah, super.key});

  final Ayah ayah;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final type = context.type;
    final sizes = ui.ThemeProvider.of(context).sizes;
    final inset = EdgeInsets.symmetric(horizontal: sizes.listInset);
    return ListenableBuilder(
      listenable: context.services.settings,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Padding(
            padding: inset,
            child: Text(
              context.muslimn.digits(l10n.ayahPosition(ayah.juz, ayah.page)),
              style: type.caption,
            ),
          ),
          DecoratedBox(
            decoration: ShapeDecoration(
              color: c.soft,
              shape: ui.SuperellipseBorder(radius: sizes.listRadius),
            ),
            child: Padding(
              padding: EdgeInsets.all(sizes.listInset),
              child: Text(
                ayah.text,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.start,
                style: type.quran(context.services.settings.quranSize, c.ink),
              ),
            ),
          ),
          if (context.translationId case final id?)
            _EditionSection(pack: id, ayah: ayah, title: l10n.translationTitle),
          if (context.tafsirId case final id?)
            _EditionSection(pack: id, ayah: ayah, title: l10n.tafsirTitle),
          if (ayah.sajdah != null)
            Padding(
              padding: inset,
              child: Row(
                spacing: 8,
                children: [
                  Icon(DeenIcons.info, size: Metrics.icon, color: c.warn),
                  Expanded(
                    child: Text(
                      ayah.sajdah == 'obligatory'
                          ? l10n.sajdahObligatory
                          : l10n.sajdahRecommended,
                      style: type.label.copyWith(color: c.warn),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A translation or a tafsir of one ayah: its text, a note when the text covers several ayat, its
/// footnotes, and the credit line its licence requires.
class _EditionSection extends StatelessWidget {
  const _EditionSection({
    required this.pack,
    required this.ayah,
    required this.title,
  });

  final String pack;
  final Ayah ayah;
  final String title;

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    final edition = services.editions.edition(pack);
    final entry = services.editions.entry(pack, ayah.surah, ayah.number);
    if (edition == null || entry == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final c = context.colors;
    final type = context.type;
    final muslimn = context.muslimn;
    final sizes = ui.ThemeProvider.of(context).sizes;
    final inset = EdgeInsets.symmetric(horizontal: sizes.listInset);
    final direction = editionDirection(edition);
    final arabic = edition.language == 'ar';
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Padding(
            padding: inset,
            child: Text(title, style: type.label.copyWith(color: c.muted)),
          ),
          DecoratedBox(
            decoration: ShapeDecoration(
              color: c.soft,
              shape: ui.SuperellipseBorder(radius: sizes.listRadius),
            ),
            child: Padding(
              padding: EdgeInsets.all(sizes.listInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  if (entry.coversSeveral)
                    Text(
                      muslimn.digits(
                        l10n.tafsirCovers(entry.firstAyah, entry.lastAyah),
                      ),
                      style: type.caption,
                    ),
                  Text(
                    entry.text,
                    textDirection: direction,
                    textAlign: TextAlign.start,
                    style: arabic
                        ? type
                              .quran(0, c.ink)
                              .copyWith(fontSize: 20, height: 1.9)
                        : type.body,
                  ),
                  if (entry.footnotes != null) ...[
                    Text(l10n.footnotesTitle, style: type.label),
                    Text(
                      entry.footnotes!,
                      textDirection: direction,
                      style: type.bodySmall.copyWith(color: c.muted),
                    ),
                  ],
                  Text(l10n.editionSource(edition.title), style: type.caption),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _Copied { none, ayah, withReference }

/// Copy, copy with reference and bookmark in the sheet's dock. The bar spills what does not fit
/// (copy with reference goes first) into its More menu; a copy says "Copied" for two seconds.
class _AyahActions extends StatefulWidget {
  const _AyahActions({required this.ayah, required this.reference});

  final Ayah ayah;
  final String reference;

  @override
  State<_AyahActions> createState() => _AyahActionsState();
}

class _AyahActionsState extends State<_AyahActions> {
  Timer? _reset;
  _Copied _copied = _Copied.none;

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  Future<void> _copy(String text, _Copied which) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copied = which);
    _reset?.cancel();
    _reset = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = _Copied.none);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = context.services.settings;
    final ayah = widget.ayah;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final bookmarked = settings.bookmarks.contains(ayah.key);
        final withReference = _copied == _Copied.withReference;
        final plain = _copied == _Copied.ayah;
        return ui.ActionsBar(
          label: widget.reference,
          actions: [
            ui.CommandAction(
              id: 'play',
              label: l10n.playAyah,
              icon: const Icon(DeenIcons.play),
              priority: 8,
              onAction: () {
                context.services.audio.play(ayah.surah, ayah.number);
                Navigator.maybeOf(context)?.maybePop();
              },
            ),
            ui.CommandAction(
              id: 'copy',
              label: plain ? l10n.copied : l10n.copyAyah,
              icon: Icon(plain ? DeenIcons.check : DeenIcons.copy),
              priority: 5,
              onAction: () => _copy(ayah.text, _Copied.ayah),
            ),
            ui.CommandAction(
              id: 'copy-reference',
              label: withReference ? l10n.copied : l10n.copyWithReference,
              icon: Icon(withReference ? DeenIcons.check : DeenIcons.quotes),
              onAction: () => _copy(
                '${ayah.text}\n— ${widget.reference}',
                _Copied.withReference,
              ),
            ),
            ui.CommandAction(
              id: 'bookmark',
              label: bookmarked ? l10n.bookmarkRemove : l10n.bookmarkAdd,
              icon: const Icon(DeenIcons.bookmark),
              // Icon only: the label ("Remove bookmark") would push the copies into More.
              display: ui.ActionDisplay.icon,
              variant: bookmarked
                  ? ui.ButtonVariant.filled
                  : ui.ButtonVariant.tonal,
              priority: 10,
              onAction: () => settings.toggleBookmark(ayah.key),
            ),
          ],
        );
      },
    );
  }
}
