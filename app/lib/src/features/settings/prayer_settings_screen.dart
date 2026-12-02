import 'package:deen_design/deen_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/models.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import '../places/place_picker.dart';

/// Calculation method, Asr rule, clock format and place: everything that moves the times.
class PrayerSettingsScreen extends StatelessWidget {
  const PrayerSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    final settings = services.settings;
    final l10n = context.l10n;
    final c = context.colors;
    final deen = context.deen;

    String angles(MethodInfo m) {
      final isha = m.ishaAngle != null
          ? context.degrees(m.ishaAngle!)
          : deen.digits(l10n.ishaAfterMaghrib(m.ishaMinutesAfterMaghrib ?? 0));
      return l10n.methodAngles(context.degrees(m.fajrAngle), isha);
    }

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final place = settings.place;
        return ui.NavigationPage(
          title: l10n.prayerSettingsTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 24,
            children: [
              if (place != null)
                ui.ListSection(
                  header: Text(l10n.placeTitle),
                  children: [
                    ui.ListRow(
                      leading: const Icon(DeenIcons.location),
                      title: Text(context.placeName(place)),
                      subtitle: Text(
                        services.places.countryName(
                          place.country,
                          context.languageCode,
                        ),
                      ),
                      chevron: true,
                      onClick: () => context.push(const PlacePickerScreen()),
                    ),
                  ],
                ),
              ui.ListSection(
                header: Text(l10n.methodTitle),
                children: [
                  for (final m in services.prayer.methods())
                    ui.ListRow(
                      key: ValueKey(m.id),
                      title: Text(context.methodName(m.id)),
                      subtitle: Text(angles(m)),
                      subtitleWrap: true,
                      trailing: m.id == settings.method
                          ? Icon(DeenIcons.check, color: c.focus)
                          : null,
                      onClick: () => settings.setMethod(m.id),
                    ),
                ],
              ),
              ui.ListSection(
                header: Text(l10n.asrTitle),
                footer: Text(l10n.asrStandard),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: ui.SegmentedControl<bool>(
                      label: l10n.asrTitle,
                      equalWidth: true,
                      value: settings.hanafiAsr,
                      onChange: settings.setHanafiAsr,
                      options: [
                        ui.SegmentOption<bool>(
                          value: false,
                          label: l10n.asrStandardShort,
                        ),
                        ui.SegmentOption<bool>(
                          value: true,
                          label: l10n.asrHanafi,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              ui.ListSection(
                header: Text(l10n.timeFormatTitle),
                children: [
                  ui.ListRow(
                    title: Text(l10n.timeFormat24),
                    trailing: ui.SlideSwitch(
                      label: l10n.timeFormat24,
                      checked: settings.use24h,
                      onCheckedChange: settings.setUse24h,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
