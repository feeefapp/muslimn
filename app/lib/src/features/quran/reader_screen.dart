import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/models.dart';
import '../../ui/format.dart';
import '../../ui/marker.dart';
import '../../ui/theme.dart';
import '../../ui/kit.dart';
import '../../data/edition_repository.dart';
import '../audio/player_bar.dart';
import 'ayah_sheet.dart';
import 'editions_ui.dart';
import 'tajweed_ui.dart';
import 'text_size.dart';

/// Reads one surah, either flowing like a mushaf page or one ayah per block. Tapping an ayah
/// opens its actions; the reading position is remembered.
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    required this.surah,
    this.initialAyah,
    this.highlight = false,
    super.key,
  });

  final int surah;
  final int? initialAyah;

  /// Select [initialAyah] on arrival (coming from a search result or a bookmark).
  final bool highlight;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  static const _flowChunk = 6;

  late final List<Ayah> _ayat;
  late final Surah _surah;
  final Map<int, GlobalKey> _keys = {};
  int? _selected;

  /// Height the page keeps clear under its floating bar (bar plus safe area), read from the kit
  /// while the content builds; the scroll stop uses it to find the first visible block.
  double _topReserve = 0;

  @override
  void initState() {
    super.initState();
    final repo = context.services.quran;
    _surah = repo.surah(widget.surah);
    _ayat = repo.ayat(widget.surah);
    if (widget.highlight) _selected = widget.initialAyah;
    final start = widget.initialAyah ?? 1;
    context.services.settings.setLastRead('${widget.surah}:$start');
    // Twice: the first frame measures the floating bar, which moves the content.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => WidgetsBinding.instance.addPostFrameCallback(
        (_) => _scrollToInitial(),
      ),
    );
  }

  /// One ayah per block: the person's choice, or always while a translation is shown (it sits under
  /// each ayah, which a flowing page has no room for).
  bool get _byVerse =>
      context.services.settings.readerByVerse || context.translationId != null;

  GlobalKey _key(int firstAyah) => _keys.putIfAbsent(firstAyah, GlobalKey.new);

  /// The first ayah of the block (a paragraph in flow mode, the ayah itself otherwise) that
  /// contains [number].
  int _blockStart(int number, bool byVerse) =>
      byVerse ? number : ((number - 1) ~/ _flowChunk) * _flowChunk + 1;

  void _scrollToInitial() {
    final initial = widget.initialAyah;
    if (initial == null || initial <= 1 || !mounted) return;
    final byVerse = _byVerse;
    final target = _keys[_blockStart(initial, byVerse)]?.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        alignment: 0.18,
        duration: Duration.zero,
      );
    }
  }

  /// Remembers the first block that is at least partly below the top bar.
  bool _onScrollEnd(ScrollNotification n) {
    if (n is! ScrollEndNotification || n.metrics.axis != Axis.vertical) {
      return false;
    }
    final viewport = n.context?.findRenderObject();
    final origin = viewport is RenderBox && viewport.attached
        ? viewport.localToGlobal(Offset.zero).dy
        : 0.0;
    final top = origin + _topReserve;
    final byVerse = _byVerse;
    final starts = byVerse
        ? [for (final a in _ayat) a.number]
        : [for (var i = 1; i <= _ayat.length; i += _flowChunk) i];
    for (final start in starts) {
      final box = _keys[start]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      final y = box.localToGlobal(Offset.zero).dy;
      if (y + box.size.height > top + 12) {
        context.services.settings.setLastRead('${widget.surah}:$start');
        break;
      }
    }
    return false;
  }

  int? _followed;

  /// The ayah a recitation starts from: the one the person picked, else where they stopped reading.
  int _startAyah() {
    final picked = _selected ?? widget.initialAyah;
    if (picked != null) return picked;
    final last = context.services.settings.lastRead;
    if (last != null && last.startsWith('${_surah.id}:')) {
      return int.tryParse(last.split(':').last) ?? 1;
    }
    return 1;
  }

  /// Keeps the ayah being recited on screen.
  void _follow(int ayah) {
    if (!mounted) return;
    final target = _keys[_blockStart(ayah, _byVerse)]?.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        alignment: 0.3,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _open(Ayah ayah) async {
    setState(() => _selected = ayah.number);
    await showAyahSheet(context, ayah);
    if (mounted) setState(() => _selected = null);
  }

  Future<void> _sizeSheet() => ui.showSheet<void>(
    context,
    builder: (_) => ui.Sheet(
      label: context.l10n.textSize,
      title: Text(context.l10n.textSize),
      detents: const [ui.SheetDetent.fit],
      child: ui.ListSection(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextSizePanel(sample: _ayat.first.text),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final services = context.services;
    final settings = services.settings;
    // The page's scroll view is the kit's; its notifications bubble up to here.
    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollEnd,
      child: ListenableBuilder(
        listenable: Listenable.merge([settings, services.audio]),
        builder: (context, _) {
          final audio = services.audio;
          final playingHere = audio.active && audio.surah == _surah.id;
          final playingAyah = playingHere ? audio.ayah : null;
          if (playingAyah != null && playingAyah != _followed) {
            _followed = playingAyah;
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _follow(playingAyah),
            );
          }
          final shown = _selected ?? playingAyah;
          final byVerse = _byVerse;
          final translationId = context.translationId;
          final translationEdition = translationId == null
              ? null
              : services.editions.edition(translationId);
          final translations = translationId == null
              ? const <int, EditionEntry>{}
              : {
                  for (final e in services.editions.surah(
                    translationId,
                    _surah.id,
                  ))
                    e.firstAyah: e,
                };
          final style = context.type.quran(
            settings.quranSize,
            context.colors.ink,
          );
          final tajweed = settings.tajweed && services.tajweed.available;
          final basmala = services.quran.info().basmala;
          final showBasmala =
              _surah.id != 1 && _surah.id != 9 && basmala != null;
          final page = MuslimnPage(
            title: context.surahName(_surah),
            titleDisplay: ui.TitleDisplay.inline,
            contentPadding: 16,
            trailing: ui.ToolbarGroup(
              label: context.surahName(_surah),
              children: [
                ui.IconButton(
                  variant: ui.ButtonVariant.text,
                  appearance: ui.ButtonAppearance.toolbar,
                  ariaLabel: playingHere && audio.playing
                      ? l10n.audioPause
                      : l10n.audioListen,
                  icon: Icon(
                    playingHere && audio.playing
                        ? DeenIcons.pause
                        : DeenIcons.play,
                  ),
                  onClick: () => playingHere
                      ? audio.toggle()
                      : audio.play(_surah.id, _startAyah()),
                ),
                ui.IconButton(
                  variant: ui.ButtonVariant.text,
                  appearance: ui.ButtonAppearance.toolbar,
                  ariaLabel: settings.readerByVerse
                      ? l10n.readerPageMode
                      : l10n.readerSurahMode,
                  icon: Icon(
                    settings.readerByVerse
                        ? DeenIcons.bookOpenText
                        : DeenIcons.list,
                  ),
                  onClick: () =>
                      settings.setReaderByVerse(!settings.readerByVerse),
                ),
                if (services.tajweed.available)
                  ui.IconButton(
                    variant: ui.ButtonVariant.text,
                    appearance: ui.ButtonAppearance.toolbar,
                    ariaLabel: l10n.tajweedTitle,
                    icon: const Icon(DeenIcons.contrast),
                    onClick: () => showTajweedSheet(context),
                  ),
                ui.IconButton(
                  variant: ui.ButtonVariant.text,
                  appearance: ui.ButtonAppearance.toolbar,
                  ariaLabel: l10n.textSize,
                  icon: const Icon(DeenIcons.textSize),
                  onClick: _sizeSheet,
                ),
              ],
            ),
            child: Builder(
              builder: (context) {
                _topReserve = ui.ScrollTopReserve.of(context);
                return Column(
                  children: [
                    _SurahBanner(surah: _surah),
                    if (showBasmala) ...[
                      const SizedBox(height: 14),
                      Text(
                        basmala,
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                        style: style,
                      ),
                    ],
                    const SizedBox(height: 10),
                    if (byVerse)
                      for (final a in _ayat)
                        KeyedSubtree(
                          key: _key(a.number),
                          child: _VerseBlock(
                            ayah: a,
                            style: style,
                            selected: shown == a.number,
                            bookmarked: settings.bookmarks.contains(a.key),
                            translation: translations[a.number]?.text,
                            translationDirection: translationEdition == null
                                ? TextDirection.ltr
                                : editionDirection(translationEdition),
                            onTap: () => _open(a),
                            tajweed: tajweed,
                          ),
                        )
                    else
                      for (var i = 0; i < _ayat.length; i += _flowChunk)
                        KeyedSubtree(
                          key: _key(i + 1),
                          child: _FlowParagraph(
                            ayat: _ayat.sublist(
                              i,
                              (i + _flowChunk).clamp(0, _ayat.length),
                            ),
                            style: style,
                            selected: shown,
                            onTap: _open,
                            tajweed: tajweed,
                          ),
                        ),
                    if (audio.active) const SizedBox(height: 96),
                  ],
                );
              },
            ),
          );
          return Stack(
            children: [
              Positioned.fill(child: page),
              const Positioned(left: 0, right: 0, bottom: 0, child: PlayerBar()),
            ],
          );
        },
      ),
    );
  }
}

/// The surah's title card: name, meaning and facts, framed by hairlines.
class _SurahBanner extends StatelessWidget {
  const _SurahBanner({required this.surah});

  final Surah surah;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    final l10n = context.l10n;
    final arabic = type.lang.isArabic;
    final facts = context.muslimn.digits(
      '${context.revelationName(surah.revelation)} · ${l10n.ayahCount(surah.ayahCount)}',
    );
    final sizes = ui.ThemeProvider.of(context).sizes;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: c.soft,
        shape: ui.SuperellipseBorder(radius: sizes.listRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              Text(
                surah.nameAr,
                textDirection: TextDirection.rtl,
                style: type.display.copyWith(
                  fontSize: arabic ? 40 : 38,
                  height: 1.5,
                  // Arabic is never tracked: it breaks the joins.
                  letterSpacing: 0,
                ),
              ),
              if (!arabic)
                Text(
                  '${surah.nameTranslit} · ${surah.nameMeaning}',
                  textAlign: TextAlign.center,
                  style: type.bodySmall.copyWith(color: c.muted),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 1,
                      child: ColoredBox(color: c.line),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Icon(DeenIcons.rubElHizb, size: 22, color: c.muted),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 1,
                      child: ColoredBox(color: c.line),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(facts, style: type.caption.copyWith(color: c.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Several ayat as one justified paragraph, each followed by its number ring.
class _FlowParagraph extends StatefulWidget {
  const _FlowParagraph({
    required this.ayat,
    required this.style,
    required this.selected,
    required this.onTap,
    required this.tajweed,
  });

  final List<Ayah> ayat;
  final TextStyle style;
  final int? selected;
  final ValueChanged<Ayah> onTap;

  /// Colour the tajweed rules.
  final bool tajweed;

  @override
  State<_FlowParagraph> createState() => _FlowParagraphState();
}

class _FlowParagraphState extends State<_FlowParagraph> {
  final List<TapGestureRecognizer> _recognizers = [];

  void _rebuildRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers
      ..clear()
      ..addAll([
        for (final a in widget.ayat)
          TapGestureRecognizer()..onTap = () => widget.onTap(a),
      ]);
  }

  @override
  void initState() {
    super.initState();
    _rebuildRecognizers();
  }

  @override
  void didUpdateWidget(_FlowParagraph old) {
    super.didUpdateWidget(old);
    if (old.ayat != widget.ayat) _rebuildRecognizers();
  }

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final highlight = c.primary.withValues(alpha: c.isDark ? 0.34 : 0.42);
    final fontSize = widget.style.fontSize ?? 28;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text.rich(
        TextSpan(
          children: [
            for (var i = 0; i < widget.ayat.length; i++) ...[
              TextSpan(
                recognizer: _recognizers[i],
                style: widget.selected == widget.ayat[i].number
                    ? TextStyle(backgroundColor: highlight)
                    : null,
                children: widget.tajweed
                    ? tajweedSpans(
                        widget.ayat[i].text,
                        context.services.tajweed.marks(
                          widget.ayat[i].surah,
                          widget.ayat[i].number,
                        ),
                        dark: c.isDark,
                        recognizer: _recognizers[i],
                      )
                    : [TextSpan(text: widget.ayat[i].text)],
              ),
              TextSpan(text: ' ', style: const TextStyle(fontSize: 1)),
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => widget.onTap(widget.ayat[i]),
                  child: AyahMark(
                    widget.ayat[i].number,
                    fontSize: fontSize,
                    selected: widget.selected == widget.ayat[i].number,
                  ),
                ),
              ),
              const TextSpan(text: ' '),
            ],
          ],
        ),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.justify,
        style: widget.style,
      ),
    );
  }
}

/// One ayah in its own block with its number and a bookmark mark. It tints while pressed.
class _VerseBlock extends StatefulWidget {
  const _VerseBlock({
    required this.ayah,
    required this.style,
    required this.selected,
    required this.bookmarked,
    required this.onTap,
    required this.tajweed,
    this.translation,
    this.translationDirection = TextDirection.ltr,
  });

  final Ayah ayah;
  final TextStyle style;
  final bool selected;
  final bool bookmarked;

  /// Colour the tajweed rules.
  final bool tajweed;

  /// The translation of this ayah, shown under it.
  final String? translation;
  final TextDirection translationDirection;
  final VoidCallback onTap;

  @override
  State<_VerseBlock> createState() => _VerseBlockState();
}

class _VerseBlockState extends State<_VerseBlock> {
  bool _down = false;

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final selected = widget.selected;
    return Semantics(
      button: true,
      label: context.muslimn.number(widget.ayah.number),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        onTap: widget.onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: selected
                ? c.primary.withValues(alpha: c.isDark ? 0.26 : 0.34)
                : _down
                ? c.soft
                : null,
            borderRadius: BorderRadius.circular(16),
            border: Border(
              bottom: BorderSide(
                color: selected
                    ? const Color(0x00000000)
                    : c.line.withValues(alpha: 0.6),
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    StarNumber(widget.ayah.number, size: 34),
                    const Spacer(),
                    if (widget.bookmarked)
                      Icon(
                        DeenIcons.bookmark,
                        size: Metrics.icon,
                        color: c.focus,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(
                    children: widget.tajweed
                        ? tajweedSpans(
                            widget.ayah.text,
                            context.services.tajweed.marks(
                              widget.ayah.surah,
                              widget.ayah.number,
                            ),
                            dark: c.isDark,
                          )
                        : [TextSpan(text: widget.ayah.text)],
                  ),
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.start,
                  style: widget.style,
                ),
                if (widget.translation != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    widget.translation!,
                    textDirection: widget.translationDirection,
                    textAlign: TextAlign.start,
                    style: context.type.body.copyWith(color: c.muted),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
