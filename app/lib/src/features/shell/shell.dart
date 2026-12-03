import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../prayer/today_screen.dart';
import '../qibla/qibla_screen.dart';
import '../quran/quran_home.dart';
import '../settings/settings_screen.dart';

/// The four destinations behind the kit's floating tab bar. Each tab keeps its own page stack
/// while hidden.
class MuslimnShell extends StatefulWidget {
  const MuslimnShell({this.initialTab = 0, super.key});

  final int initialTab;

  @override
  State<MuslimnShell> createState() => _MuslimnShellState();
}

class _MuslimnShellState extends State<MuslimnShell> {
  static const _ids = ['today', 'quran', 'qibla', 'settings'];
  late String _tab = _ids[widget.initialTab];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ui.TabView(
      label: 'Muslimn',
      value: _tab,
      onChange: (id) => setState(() => _tab = id),
      tabs: [
        ui.Tab(
          id: 'today',
          label: l10n.tabToday,
          icon: const Icon(DeenIcons.sunHorizon),
          content: MuslimnStack(label: l10n.tabToday, root: const TodayScreen()),
        ),
        ui.Tab(
          id: 'quran',
          label: l10n.tabQuran,
          icon: const Icon(DeenIcons.bookOpenText),
          content: MuslimnStack(label: l10n.tabQuran, root: const QuranHome()),
        ),
        ui.Tab(
          id: 'qibla',
          label: l10n.tabQibla,
          icon: const Icon(DeenIcons.qibla),
          content: MuslimnStack(label: l10n.tabQibla, root: const QiblaScreen()),
        ),
        ui.Tab(
          id: 'settings',
          label: l10n.tabSettings,
          icon: const Icon(DeenIcons.settings),
          content: MuslimnStack(
            label: l10n.tabSettings,
            root: const SettingsScreen(),
          ),
        ),
      ],
    );
  }
}
