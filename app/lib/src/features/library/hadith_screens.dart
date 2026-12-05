import 'dart:async';

import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/hadith_repository.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';

TextStyle _hadithStyle(BuildContext context, {double size = 22}) => context.type
    .quran(0, context.colors.ink)
    .copyWith(fontSize: size, height: 1.9, letterSpacing: 0);

/// One collection: its hadith in order, 40 at a time, with search-as-you-type over the whole book.
class HadithBookScreen extends StatefulWidget {
  const HadithBookScreen({required this.pack, super.key});

  final String pack;

  @override
  State<HadithBookScreen> createState() => _HadithBookScreenState();
}

class _HadithBookScreenState extends State<HadithBookScreen> {
  static const _page = 40;
  static const _hits = 40;

  final _controller = TextEditingController();
  final List<HadithEntry> _loaded = [];

  @override
  void initState() {
    super.initState();
    _loaded.addAll(context.services.hadith.range(widget.pack, limit: _page));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _more() => setState(() {
    final from = _loaded.isEmpty ? 1 : _loaded.last.number + 1;
    _loaded.addAll(
      context.services.hadith.range(widget.pack, from: from, limit: _page),
    );
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final repo = context.services.hadith;
    final collection = repo.collection(widget.pack)!;
    return MuslimnPage(
      title: collection.name(context.languageCode),
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final query = _controller.text.trim();
          final hits = query.isEmpty
              ? const <HadithHit>[]
              : repo.search(widget.pack, query, limit: _hits);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              ui.TextField(
                variant: ui.ControlVariant.tonal,
                controller: _controller,
                placeholder: l10n.hadithSearchHint,
                ariaLabel: l10n.hadithSearchHint,
                textInputAction: TextInputAction.search,
                leadingIcon: const Icon(DeenIcons.search),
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
              if (query.isNotEmpty && hits.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l10n.hadithNone(query),
                    textAlign: TextAlign.center,
                    style: context.type.body.copyWith(
                      color: context.colors.muted,
                    ),
                  ),
                )
              else if (query.isNotEmpty)
                ui.ListSection(
                  header: Text(
                    context.muslimn.digits(l10n.searchCount(hits.length)),
                  ),
                  children: [
                    for (final h in hits) _HadithRow(pack: widget.pack, hit: h),
                  ],
                )
              else ...[
                ui.ListSection(
                  header: Text(
                    context.muslimn.digits(l10n.hadithCount(collection.count)),
                  ),
                  footer: Text(collection.attribution),
                  children: [
                    for (final h in _loaded)
                      _HadithRow(
                        pack: widget.pack,
                        hit: HadithHit(entry: h, spans: const []),
                      ),
                  ],
                ),
                if (_loaded.isNotEmpty &&
                    _loaded.last.number < collection.count)
                  ui.Button(
                    variant: ui.ButtonVariant.tonal,
                    onClick: _more,
                    children: [Text(l10n.hadithShowMore)],
                  ),
              ],
              SizedBox(height: MediaQuery.viewInsetsOf(context).bottom),
            ],
          );
        },
      ),
    );
  }
}

class _HadithRow extends StatelessWidget {
  const _HadithRow({required this.pack, required this.hit});

  final String pack;
  final HadithHit hit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final entry = hit.entry;
    final mark = c.primary.withValues(alpha: c.isDark ? 0.42 : 0.55);
    final (text, spans) = _window(entry.text, hit.spans);
    return ui.ListRow(
      title: Text(
        context.muslimn.digits(
          context.l10n.hadithNumber(context.muslimn.number(entry.number)),
        ),
      ),
      subtitleWrap: true,
      subtitle: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text.rich(
          highlighted(text, spans, _hadithStyle(context, size: 20), mark),
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.start,
          maxLines: 5,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      chevron: true,
      onClick: () =>
          context.push(HadithDetailScreen(pack: pack, number: entry.number)),
    );
  }
}

/// A hadith can run to thousands of characters and a match sit deep inside it: show the stretch
/// around the first match (with ellipses) so the row displays what was found.
(String, List<(int, int)>) _window(String text, List<(int, int)> spans) {
  if (spans.isEmpty || spans.first.$1 < 80) return (text, spans);
  var start = text.indexOf(' ', spans.first.$1 - 60);
  if (start < 0 || start > spans.first.$1) start = spans.first.$1;
  start += 1;
  final shifted = [
    for (final (a, b) in spans)
      if (a >= start) (a - start + 2, b - start + 2),
  ];
  return ('… ${text.substring(start)}', shifted);
}

/// [text] with the [spans] (UTF-16 ranges from the core) painted with a highlight.
TextSpan highlighted(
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

/// One hadith in full, marked ungraded, with its source and a way to copy it with its reference.
class HadithDetailScreen extends StatefulWidget {
  const HadithDetailScreen({
    required this.pack,
    required this.number,
    super.key,
  });

  final String pack;
  final int number;

  @override
  State<HadithDetailScreen> createState() => _HadithDetailScreenState();
}

class _HadithDetailScreenState extends State<HadithDetailScreen> {
  Timer? _reset;
  bool _copied = false;
  late int _number = widget.number;

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copied = true);
    _reset?.cancel();
    _reset = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final repo = context.services.hadith;
    final collection = repo.collection(widget.pack)!;
    final name = collection.name(context.languageCode);
    final hadith = repo.get(widget.pack, _number);
    final c = context.colors;
    final type = context.type;
    if (hadith == null) return MuslimnPage(title: name);
    final reference = '$name, ${l10n.hadithNumber('${hadith.number}')}';
    return MuslimnPage(
      title: context.muslimn.digits(
        l10n.hadithNumber(context.muslimn.number(hadith.number)),
      ),
      subtitle: Text(name),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Text(
            hadith.text,
            textDirection: TextDirection.rtl,
            style: _hadithStyle(context, size: 26),
          ),
          Text(
            '${l10n.hadithUngraded}. ${l10n.hadithUngradedNote}',
            style: type.caption.copyWith(color: c.muted),
          ),
          Text(collection.attribution, style: type.caption),
          ui.Button(
            variant: ui.ButtonVariant.tonal,
            onClick: () => _copy('${hadith.text}\n\n$reference'),
            children: [
              Icon(_copied ? DeenIcons.check : DeenIcons.copy),
              Text(_copied ? l10n.copied : l10n.copyWithReference),
            ],
          ),
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: ui.Button(
                  variant: ui.ButtonVariant.text,
                  disabled: hadith.number <= 1,
                  onClick: () => setState(() => _number = hadith.number - 1),
                  children: [Text(l10n.hadithPrevious)],
                ),
              ),
              Expanded(
                child: ui.Button(
                  variant: ui.ButtonVariant.text,
                  disabled: hadith.number >= collection.count,
                  onClick: () => setState(() => _number = hadith.number + 1),
                  children: [Text(l10n.hadithNext)],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
