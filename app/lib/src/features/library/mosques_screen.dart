import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/mosque_repository.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';

/// The nearest mosques to the city chosen in Settings, from the offline OpenStreetMap pack.
/// No location permission: the city centre is the point, and the note says so.
class MosquesScreen extends StatelessWidget {
  const MosquesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = context.type;
    final c = context.colors;
    final services = context.services;
    final place = services.settings.place;
    final language = context.languageCode;
    final mosques = place == null
        ? const <NearMosque>[]
        : services.mosques.nearest(place.latitude, place.longitude);

    return MuslimnPage(
      title: l10n.mosquesTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          if (place == null)
            Text(l10n.mosquesNoPlace, style: type.body.copyWith(color: c.muted))
          else if (mosques.isEmpty)
            Text(l10n.mosquesNone, style: type.body.copyWith(color: c.muted))
          else
            ui.ListSection(
              header: Text(l10n.mosquesNear(context.placeName(place))),
              children: [
                for (final m in mosques)
                  ui.ListRow(
                    leading: const Icon(DeenIcons.mosque),
                    title: Text(m.displayName(language) ?? l10n.mosquesUnnamed),
                    subtitle: Text(
                      '${_distance(context, m.distanceMeters)} · ${_direction(context, m.bearing)}',
                    ),
                  ),
              ],
            ),
          Text(l10n.mosquesNote, style: type.caption),
        ],
      ),
    );
  }

  static String _distance(BuildContext context, double meters) {
    final l10n = context.l10n;
    final digits = context.muslimn.digits;
    if (meters < 1000) {
      return l10n.distanceMeters(digits('${(meters / 10).round() * 10}'));
    }
    final km = meters / 1000;
    return l10n.distanceKm(
      digits(km < 10 ? km.toStringAsFixed(1) : '${km.round()}'),
    );
  }

  static String _direction(BuildContext context, double bearing) {
    final l10n = context.l10n;
    final names = [
      l10n.dirN,
      l10n.dirNE,
      l10n.dirE,
      l10n.dirSE,
      l10n.dirS,
      l10n.dirSW,
      l10n.dirW,
      l10n.dirNW,
    ];
    return names[((bearing % 360) / 45).round() % 8];
  }
}
