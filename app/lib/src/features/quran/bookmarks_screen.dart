import 'package:deen_design/deen_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/models.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/marker.dart';
import '../../ui/theme.dart';
import 'ayah_sheet.dart';
import 'reader_screen.dart';

/// Every bookmarked ayah, in Quran order.
class BookmarksScreen extends StatelessWidget {
  const BookmarksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    return ListenableBuilder(
      listenable: services.settings,
      builder: (context, _) {
        final ayat = <Ayah>[
          for (final key in services.settings.bookmarks)
            services.quran.ayah(
              int.parse(key.split(':')[0]),
              int.parse(key.split(':')[1]),
            ),
        ]..sort((a, b) => a.ordinal.compareTo(b.ordinal));
        return ui.NavigationPage(
          title: context.l10n.bookmarks,
          child: ayat.isEmpty
              ? const _Empty()
              : ui.ListSection(
                  label: context.l10n.bookmarks,
                  children: [for (final a in ayat) _BookmarkRow(ayah: a)],
                ),
        );
      },
    );
  }
}

/// Nothing saved yet: what this page is for, centred.
class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: 300,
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
              Icon(DeenIcons.bookmark, size: 40, color: c.muted),
              Text(
                context.l10n.noBookmarks,
                textAlign: TextAlign.center,
                style: context.type.body.copyWith(color: c.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookmarkRow extends StatelessWidget {
  const _BookmarkRow({required this.ayah});

  final Ayah ayah;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return ui.ListRow(
      leading: StarNumber(ayah.number, size: 32),
      title: Text(ayahReference(context, ayah)),
      subtitle: Text(
        ayah.text.split(' ').take(8).join(' '),
        textDirection: TextDirection.rtl,
        style: type.quran(0, context.colors.muted).copyWith(fontSize: 16),
      ),
      trailing: ui.IconButton(
        variant: ui.ButtonVariant.text,
        controlSize: ui.ControlSize.small,
        ariaLabel: context.l10n.bookmarkRemove,
        icon: const Icon(DeenIcons.trash),
        onClick: () => context.services.settings.toggleBookmark(ayah.key),
      ),
      onClick: () => context.push(
        ReaderScreen(
          surah: ayah.surah,
          initialAyah: ayah.number,
          highlight: true,
        ),
      ),
    );
  }
}
