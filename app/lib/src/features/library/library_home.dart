import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import 'adhkar_screens.dart';
import 'ask_screen.dart';
import 'hadith_screens.dart';
import 'map_screen.dart';
import 'mosques_screen.dart';

/// The Library tab: the hadith collections, and the other books of the app as they arrive.
class LibraryHome extends StatelessWidget {
  const LibraryHome({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final language = context.languageCode;
    final collections = context.services.hadith.available();
    final sections = context.services.adhkar.sections();
    return MuslimnPage(
      title: l10n.libraryTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          ui.ListSection(
            children: [
              ui.ListRow(
                leading: const Icon(DeenIcons.sparkle),
                title: Text(l10n.askTitle),
                chevron: true,
                onClick: () => context.push(const AskScreen()),
              ),
              ui.ListRow(
                leading: const Icon(DeenIcons.mosque),
                title: Text(l10n.mosquesTitle),
                chevron: true,
                onClick: () => context.push(const MosquesScreen()),
              ),
              ui.ListRow(
                leading: const Icon(DeenIcons.location),
                title: Text(l10n.mapTitle),
                chevron: true,
                onClick: () => context.push(const MapScreen()),
              ),
            ],
          ),
          if (sections.isNotEmpty)
            ui.ListSection(
              header: Text(l10n.adhkarTitle),
              children: [
                for (final s in sections)
                  ui.ListRow(
                    leading: const Icon(DeenIcons.tasbih),
                    title: Text(s.title.of(language)),
                    chevron: true,
                    onClick: () =>
                        context.push(AdhkarSectionScreen(section: s)),
                  ),
              ],
            ),
          if (collections.isNotEmpty)
            ui.ListSection(
              header: Text(l10n.hadithTitle),
              footer: Text(l10n.hadithUngradedNote),
              children: [
                for (final c in collections)
                  ui.ListRow(
                    leading: const Icon(DeenIcons.scroll),
                    title: Text(c.name(language)),
                    subtitle: Text(
                      context.muslimn.digits(l10n.hadithCount(c.count)),
                    ),
                    chevron: true,
                    onClick: () => context.push(HadithBookScreen(pack: c.id)),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
