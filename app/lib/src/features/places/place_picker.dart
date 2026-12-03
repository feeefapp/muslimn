import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/models.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';

/// A search field over the offline city list, with a short suggestion list before typing. Lays
/// itself out as plain page content (no scroll of its own), so it sits inside a
/// [ui.NavigationPage].
class PlaceSearch extends StatefulWidget {
  const PlaceSearch({required this.onPick, this.selected, super.key});

  final ValueChanged<Place> onPick;
  final Place? selected;

  @override
  State<PlaceSearch> createState() => _PlaceSearchState();
}

class _PlaceSearchState extends State<PlaceSearch> {
  String _query = '';

  String? _deviceCountry() =>
      WidgetsBinding.instance.platformDispatcher.locale.countryCode;

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    final c = context.colors;
    final l10n = context.l10n;
    final lang = context.languageCode;
    final results = _query.trim().isEmpty
        ? services.places.suggested(countryCode: _deviceCountry())
        : services.places.search(_query);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        ui.TextField(
          ariaLabel: l10n.obPlaceSearch,
          placeholder: l10n.obPlaceSearch,
          textInputAction: TextInputAction.search,
          leadingIcon: const Icon(DeenIcons.search),
          value: _query,
          onValueChange: (value) => setState(() => _query = value),
          trailing: _query.isEmpty
              ? null
              : ui.IconButton(
                  variant: ui.ButtonVariant.text,
                  controlSize: ui.ControlSize.small,
                  ariaLabel: l10n.clear,
                  onClick: () => setState(() => _query = ''),
                  icon: const Icon(DeenIcons.x),
                ),
        ),
        if (results.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              l10n.searchNone(_query),
              textAlign: TextAlign.center,
              style: context.type.bodySmall.copyWith(color: c.muted),
            ),
          )
        else
          ui.ListSection(
            label: l10n.placeTitle,
            children: [
              for (final p in results)
                ui.ListRow(
                  key: ValueKey(p.id),
                  leading: const Icon(DeenIcons.location),
                  title: Text(p.name(lang)),
                  subtitle: Text(services.places.countryName(p.country, lang)),
                  selected: p == widget.selected,
                  trailing: p == widget.selected
                      ? Icon(DeenIcons.checkCircle, color: c.focus)
                      : null,
                  onClick: () => widget.onPick(p),
                ),
            ],
          ),
      ],
    );
  }
}

/// The page opened from Today, Qibla and Settings: pick a city, and the page closes.
class PlacePickerScreen extends StatelessWidget {
  const PlacePickerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.services.settings;
    return MuslimnPage(
      title: context.l10n.placeTitle,
      child: PlaceSearch(
        selected: settings.place,
        onPick: (place) async {
          await settings.setPlace(place);
          if (context.mounted) context.pop();
        },
      ),
    );
  }
}
