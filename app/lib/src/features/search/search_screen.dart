import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/models.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import '../quran/ayah_sheet.dart';
import '../quran/reader_screen.dart';

/// Search-as-you-type over the Arabic text of the Quran, with the matched words highlighted.
/// Diacritics, alef forms and Persian letters are ignored by the core, so what you type matches
/// what you mean.
class SearchScreen extends StatefulWidget {
  const SearchScreen({this.initialQuery = '', super.key});

  final String initialQuery;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _limit = 40;

  late final TextEditingController _controller = TextEditingController(
    text: widget.initialQuery,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return MuslimnPage(
      title: l10n.searchTitle,
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final query = _controller.text.trim();
          final all = query.isEmpty
              ? const <SearchHit>[]
              : context.services.quran.search(query, limit: _limit + 1);
          final hits = all.take(_limit).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              ui.TextField(
                variant: ui.ControlVariant.tonal,
                controller: _controller,
                placeholder: l10n.searchHint,
                ariaLabel: l10n.searchTitle,
                autofocus: widget.initialQuery.isEmpty,
                textInputAction: TextInputAction.search,
                leadingIcon: const Icon(DeenIcons.search),
                trailing: _controller.text.isEmpty
                    ? null
                    : ui.IconButton(
                        variant: ui.ButtonVariant.text,
                        controlSize: ui.ControlSize.small,
                        ariaLabel: l10n.clear,
                        icon: const Icon(DeenIcons.x),
                        onClick: _controller.clear,
                      ),
              ),
              if (hits.isEmpty)
                _Empty(query: query)
              else
                _Results(hits: hits, more: all.length > _limit),
              // The keyboard covers the page's bottom: leave room to scroll the last results clear.
              SizedBox(height: MediaQuery.viewInsetsOf(context).bottom),
            ],
          );
        },
      ),
    );
  }
}

/// Nothing typed yet, or nothing found: what to do next.
class _Empty extends StatelessWidget {
  const _Empty({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final type = context.type;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: 240,
        minWidth: double.infinity,
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Semantics(
          liveRegion: true,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              Icon(
                DeenIcons.search,
                size: 40,
                color: c.muted.withValues(alpha: 0.8),
              ),
              Text(
                query.isNotEmpty ? l10n.searchNone(query) : l10n.searchEmpty,
                textAlign: TextAlign.center,
                style: type.body.copyWith(
                  color: c.muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                l10n.searchArabicOnly,
                textAlign: TextAlign.center,
                style: type.caption,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.hits, required this.more});

  final List<SearchHit> hits;

  /// More ayat matched than are listed.
  final bool more;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ui.ListSection(
      header: Text(
        context.muslimn.digits(
          more
              ? l10n.searchCountMore(hits.length)
              : l10n.searchCount(hits.length),
        ),
      ),
      children: [for (final hit in hits) _ResultRow(hit: hit)],
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.hit});

  final SearchHit hit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    final ayah = hit.ayah;
    final highlight = c.primary.withValues(alpha: c.isDark ? 0.42 : 0.55);
    final base = type.quran(0, c.ink).copyWith(fontSize: 25);

    return ui.ListRow(
      title: Text(ayahReference(context, ayah)),
      // Under the title, not beside the text: the ayah gets the row's whole width.
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.muslimn.digits(context.l10n.ayahPosition(ayah.juz, ayah.page)),
          ),
          // Room under the last line for the marks below the baseline.
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text.rich(
              _highlighted(ayah.text, hit.spans, base, highlight),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.start,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      subtitleWrap: true,
      onClick: () => context.push(
        ReaderScreen(
          surah: ayah.surah,
          initialAyah: ayah.number,
          highlight: true,
        ),
      ),
    );
  }

  /// [text] with the [spans] (UTF-16 ranges from the core) painted with a highlight.
  static TextSpan _highlighted(
    String text,
    List<(int, int)> spans,
    TextStyle base,
    Color mark,
  ) {
    final children = <TextSpan>[];
    var at = 0;
    for (final (start, end) in spans) {
      if (start < at || end > text.length) continue;
      if (start > at) children.add(TextSpan(text: text.substring(at, start)));
      children.add(
        TextSpan(
          text: text.substring(start, end),
          style: TextStyle(backgroundColor: mark),
        ),
      );
      at = end;
    }
    if (at < text.length) children.add(TextSpan(text: text.substring(at)));
    return TextSpan(style: base, children: children);
  }
}
