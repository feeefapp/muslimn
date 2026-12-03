import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/models.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/marker.dart';
import '../../ui/theme.dart';
import '../search/search_screen.dart';
import 'bookmarks_screen.dart';
import 'reader_screen.dart';

/// The Quran tab: every surah or every juz, with a dock to continue where you stopped.
class QuranHome extends StatefulWidget {
  const QuranHome({super.key});

  @override
  State<QuranHome> createState() => _QuranHomeState();
}

class _QuranHomeState extends State<QuranHome> {
  bool _byJuz = false;

  /// The two lists are built once and reused: the kit's list section is not lazy, so rebuilding
  /// 114 rows whenever the reading position changes (the reader writes it on every scroll stop)
  /// would be wasted work.
  late final Widget _surahList = ui.ListSection(
    children: [
      for (var id = 1; id <= 114; id++)
        _SurahRow(surah: context.services.quran.surah(id)),
    ],
  );
  late final Widget _juzList = ui.ListSection(
    children: [for (var juz = 1; juz <= 30; juz++) _JuzRow(juz: juz)],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = context.services.settings;
    final c = context.colors;
    final sizes = ui.ThemeProvider.of(context).sizes;

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final last = settings.lastRead;
        return MuslimnPage(
          title: l10n.quranTitle,
          trailing: ui.ToolbarGroup(
            label: l10n.quranTitle,
            children: [
              ui.IconButton(
                variant: ui.ButtonVariant.text,
                appearance: ui.ButtonAppearance.toolbar,
                ariaLabel: l10n.searchTitle,
                icon: const Icon(DeenIcons.search),
                onClick: () => context.push(const SearchScreen()),
              ),
              ui.IconButton(
                variant: ui.ButtonVariant.text,
                appearance: ui.ButtonAppearance.toolbar,
                ariaLabel: l10n.bookmarks,
                icon: const Icon(DeenIcons.bookmark),
                onClick: () => context.push(const BookmarksScreen()),
              ),
            ],
          ),
          bottom: last == null ? null : _continueDock(context, last),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: c.soft,
                  shape: ui.SuperellipseBorder(radius: sizes.radiusControl),
                ),
                child: ui.SegmentedControl<bool>(
                  label: l10n.quranTitle,
                  equalWidth: true,
                  value: _byJuz,
                  onChange: (v) => setState(() => _byJuz = v),
                  options: [
                    ui.SegmentOption<bool>(value: false, label: l10n.segSurahs),
                    ui.SegmentOption<bool>(value: true, label: l10n.segJuz),
                  ],
                ),
              ),
              _byJuz ? _juzList : _surahList,
            ],
          ),
        );
      },
    );
  }

  /// The last reading position (`surah:ayah`) as a status tile with one action.
  Widget _continueDock(BuildContext context, String keyString) {
    final parts = keyString.split(':');
    final surahId = int.parse(parts[0]);
    final number = int.parse(parts[1]);
    final surah = context.services.quran.surah(surahId);
    final l10n = context.l10n;
    return ui.Dock(
      label: l10n.continueReading,
      content: Text(
        '${context.surahName(surah)} ${context.muslimn.number(number)}',
      ),
      children: [
        ui.Button(
          variant: ui.ButtonVariant.filled,
          onClick: () =>
              context.push(ReaderScreen(surah: surahId, initialAyah: number)),
          children: [
            const Icon(DeenIcons.bookOpenText),
            Text(l10n.continueReading),
          ],
        ),
      ],
    );
  }
}

class _SurahRow extends StatelessWidget {
  const _SurahRow({required this.surah});

  final Surah surah;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = context.type;
    final c = context.colors;
    final arabic = type.lang.isArabic;
    final meta =
        '${context.revelationName(surah.revelation)} · ${l10n.ayahCount(surah.ayahCount)}';
    return ui.ListRow(
      leading: StarNumber(surah.id, size: 32),
      title: Text(context.surahName(surah)),
      subtitleWrap: true,
      subtitle: Text(
        arabic
            ? context.muslimn.digits(meta)
            : '${surah.nameMeaning} · ${context.muslimn.digits(meta)}',
      ),
      trailing: arabic
          ? Text(surah.nameTranslit, textDirection: TextDirection.ltr)
          : Text(
              surah.nameAr,
              textDirection: TextDirection.rtl,
              style: type.title.copyWith(
                fontSize: 22,
                // Arabic is never tracked: it breaks the joins.
                letterSpacing: 0,
                color: c.ink.withValues(alpha: 0.85),
              ),
            ),
      chevron: true,
      onClick: () => context.push(ReaderScreen(surah: surah.id)),
    );
  }
}

class _JuzRow extends StatelessWidget {
  const _JuzRow({required this.juz});

  final int juz;

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    final type = context.type;
    final start = services.quran.juzStart(juz);
    final surah = services.quran.surah(start.surah);
    final snippet = start.text.split(' ').take(5).join(' ');
    return ui.ListRow(
      leading: StarNumber(juz, size: 32),
      title: Text(context.muslimn.digits(context.l10n.juzTitle(juz))),
      subtitle: Text(
        '${context.surahName(surah)} ${context.muslimn.number(start.number)}',
      ),
      trailing: Text(
        snippet,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textDirection: TextDirection.rtl,
        style: type
            .quran(0, context.colors.ink.withValues(alpha: 0.8))
            .copyWith(fontSize: 19),
      ),
      chevron: true,
      onClick: () => context.push(
        ReaderScreen(surah: start.surah, initialAyah: start.number),
      ),
    );
  }
}
