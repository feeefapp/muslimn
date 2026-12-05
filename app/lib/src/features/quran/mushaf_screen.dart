import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/models.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/marker.dart';
import '../../ui/theme.dart';
import 'ayah_sheet.dart';
import 'tajweed_ui.dart';

/// The Quran by Madinah mushaf page (1..604): swipe or use the buttons to turn pages. The text
/// of a page is the ayat that Tanzil's metadata puts on it, flowing in the reader's font; the
/// line breaks are the screen's, not the printed mushaf's (that layout needs a font and line data
/// we do not have the right to ship).
class MushafScreen extends StatefulWidget {
  const MushafScreen({this.page = 1, super.key});

  final int page;

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen> {
  static const pages = 604;

  late int _page = widget.page.clamp(1, pages);
  bool _forward = true;
  final List<TapGestureRecognizer> _taps = [];

  @override
  void dispose() {
    for (final t in _taps) {
      t.dispose();
    }
    super.dispose();
  }

  void _go(int page) {
    final next = page.clamp(1, pages);
    if (next == _page) return;
    setState(() {
      _forward = next > _page;
      _page = next;
    });
    final first = context.services.quran.page(next).firstOrNull;
    if (first != null) {
      context.services.settings.setLastRead('${first.surah}:${first.number}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final services = context.services;
    final settings = services.settings;
    final ayat = services.quran.page(_page);
    final surahs = <int>[];
    for (final a in ayat) {
      if (!surahs.contains(a.surah)) surahs.add(a.surah);
    }
    final title = surahs
        .map((id) => context.surahName(services.quran.surah(id)))
        .join(' · ');
    return MuslimnPage(
      title: title.isEmpty ? l10n.mushafTitle : title,
      titleDisplay: ui.TitleDisplay.inline,
      contentPadding: 16,
      trailing: services.tajweed.available
          ? ui.ToolbarGroup(
              label: l10n.tajweedTitle,
              children: [
                ui.IconButton(
                  variant: ui.ButtonVariant.text,
                  appearance: ui.ButtonAppearance.toolbar,
                  ariaLabel: l10n.tajweedTitle,
                  icon: const Icon(DeenIcons.contrast),
                  onClick: () => showTajweedSheet(context),
                ),
              ],
            )
          : null,
      child: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => GestureDetector(
          behavior: HitTestBehavior.translucent,
          // A mushaf turns right to left: a swipe to the right goes on.
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v > 300) _go(_page + 1);
            if (v < -300) _go(_page - 1);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              _Header(page: _page, juz: ayat.firstOrNull?.juz),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: Offset(_forward ? -0.06 : 0.06, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey(_page),
                  child: _body(context, ayat),
                ),
              ),
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: ui.Button(
                      variant: ui.ButtonVariant.tonal,
                      disabled: _page >= pages,
                      onClick: () => _go(_page + 1),
                      children: [
                        const Icon(DeenIcons.arrowLeft),
                        Text(l10n.mushafNext),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ui.Button(
                      variant: ui.ButtonVariant.tonal,
                      disabled: _page <= 1,
                      onClick: () => _go(_page - 1),
                      children: [
                        Text(l10n.mushafPrevious),
                        const Icon(DeenIcons.arrowRight),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, List<Ayah> ayat) {
    final c = context.colors;
    final services = context.services;
    final settings = services.settings;
    final style = context.type.quran(settings.quranSize, c.ink);
    final tajweed = settings.tajweed && services.tajweed.available;
    final basmala = services.quran.info().basmala;
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
    final children = <Widget>[];
    var run = <InlineSpan>[];
    void flush() {
      if (run.isEmpty) return;
      children.add(
        Text.rich(
          TextSpan(children: run),
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.justify,
          style: style,
        ),
      );
      run = <InlineSpan>[];
    }

    for (final a in ayat) {
      if (a.number == 1) {
        flush();
        children.add(_SurahStart(surah: services.quran.surah(a.surah)));
        if (a.surah != 1 && a.surah != 9 && basmala != null) {
          children.add(
            Text(
              basmala,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: style,
            ),
          );
        }
      }
      final tap = TapGestureRecognizer()
        ..onTap = () => showAyahSheet(context, a);
      _taps.add(tap);
      run.add(
        TextSpan(
          recognizer: tap,
          children: tajweed
              ? tajweedSpans(
                  a.text,
                  services.tajweed.marks(a.surah, a.number),
                  dark: c.isDark,
                  recognizer: tap,
                )
              : [TextSpan(text: a.text)],
        ),
      );
      run.add(const TextSpan(text: ' ', style: TextStyle(fontSize: 1)));
      run.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => showAyahSheet(context, a),
            child: AyahMark(a.number, fontSize: style.fontSize ?? 28),
          ),
        ),
      );
      run.add(const TextSpan(text: ' '));
    }
    flush();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: children,
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.page, required this.juz});

  final int page;
  final int? juz;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final digits = context.muslimn.digits;
    final type = context.type;
    final c = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          digits(l10n.pageTitle(page)),
          style: type.caption.copyWith(color: c.muted),
        ),
        if (juz != null)
          Text(
            digits(l10n.juzTitle(juz!)),
            style: type.caption.copyWith(color: c.muted),
          ),
      ],
    );
  }
}

/// The name of a surah that starts on this page, between hairlines.
class _SurahStart extends StatelessWidget {
  const _SurahStart({required this.surah});

  final Surah surah;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.symmetric(horizontal: BorderSide(color: c.line)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            surah.nameAr,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: type.title,
          ),
        ),
      ),
    );
  }
}
