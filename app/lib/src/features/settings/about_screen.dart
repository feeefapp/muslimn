import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import '../../app/app_info.dart';
import '../../app/services.dart';
import '../../data/edition_repository.dart';
import '../../ui/emblem.dart';
import '../../ui/format.dart';
import '../../ui/theme.dart';
import '../../ui/kit.dart';

/// What Muslimn is, what it keeps private, and every source it owes credit to.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    final l10n = context.l10n;
    final c = context.colors;
    final type = context.type;
    final muslimn = context.muslimn;
    final pack = services.quran.info();
    final licenseNotice = pack.licenseNotice?.trim() ?? '';

    return MuslimnPage(
      title: l10n.aboutTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 24,
        children: [
          Column(
            spacing: 4,
            children: [
              const MuslimnEmblem(size: 112),
              const SizedBox(height: 10),
              Text(l10n.appName, style: type.headline),
              Text(
                muslimn.digits(l10n.version(appVersion)),
                style: type.caption,
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  l10n.aboutTagline,
                  textAlign: TextAlign.center,
                  style: type.bodySmall.copyWith(color: c.muted),
                ),
              ),
            ],
          ),
          ui.Notice(
            icon: const Icon(DeenIcons.eyeSlash, size: 16),
            title: Text(l10n.aboutPrivacyTitle),
            child: Text(l10n.aboutPrivacyBody, style: type.bodySmall),
          ),
          ui.ListSection(
            header: Text(l10n.creditsTitle),
            footer: Text(l10n.creditsBody),
            children: [
              for (final s in pack.sources)
                _credit(
                  title: s.name,
                  line: l10n.licenseLabel(context.licenseName(s.license)),
                  detail: s.attribution,
                ),
              for (final e in [
                ...services.editions.available(EditionKind.translation),
                ...services.editions.available(EditionKind.tafsir),
              ])
                _credit(title: e.title, line: e.attribution),
              if (services.hadith.available() case [final first, ...])
                _credit(title: l10n.hadithTitle, line: first.attribution),
              _credit(title: l10n.creditMosques, line: l10n.creditMosquesLine),
              _credit(title: l10n.tajweedTitle, line: l10n.creditTajweedLine),
              _credit(title: l10n.creditMap, line: l10n.creditMapLine),
              _credit(title: l10n.creditPlaces, line: l10n.creditPlacesLine),
              _credit(title: l10n.creditFonts, line: l10n.creditFontsLine),
              _credit(title: l10n.creditMethod, line: l10n.creditMethodLine),
              _credit(title: l10n.creditPhotos, line: l10n.creditPhotosLine),
            ],
          ),
          ui.ListSection(
            children: [
              ui.ListRow(
                leading: Icon(DeenIcons.checkCircle, color: c.focus),
                title: Text(
                  muslimn.digits(l10n.packLabel(pack.id, pack.version)),
                ),
                subtitle: Text(l10n.verifiedPack),
                subtitleWrap: true,
              ),
              ui.ListRow(
                leading: const Icon(DeenIcons.package),
                title: Text(l10n.openSource),
                subtitle: Text(l10n.codeLicenseLine),
                subtitleWrap: true,
              ),
            ],
          ),
          if (licenseNotice.isNotEmpty)
            ui.ListSection(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: _Notice(text: licenseNotice),
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              l10n.mistakeNote,
              textAlign: TextAlign.center,
              style: type.caption,
            ),
          ),
        ],
      ),
    );
  }

  /// A row, not a widget: the list reads its rows' `leading` to place hairlines. The title may
  /// wrap, since a source's name is credit that must never be cut off.
  static ui.ListRow _credit({
    required String title,
    required String line,
    String? detail,
  }) {
    final extra = detail?.trim() ?? '';
    return ui.ListRow(
      title: Text(title, softWrap: true, maxLines: 4),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [Text(line), if (extra.isNotEmpty) Text(extra)],
      ),
      subtitleWrap: true,
    );
  }
}

/// The upstream copyright block, word for word. Lines that are only `=` signs are decoration,
/// so they are drawn as hairlines instead of wrapping across the screen.
class _Notice extends StatelessWidget {
  const _Notice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = context.type.caption.copyWith(fontSize: 11, height: 1.5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final line in text.split('\n'))
          if (RegExp(r'^=+$').hasMatch(line.trim()))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: SizedBox(
                height: 1,
                width: double.infinity,
                child: ColoredBox(color: c.line),
              ),
            )
          else
            Text(
              line.isEmpty ? ' ' : line,
              textDirection: TextDirection.ltr,
              style: style,
            ),
      ],
    );
  }
}
