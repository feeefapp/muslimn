import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../ui/adaptive.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import '../library/library_home.dart';
import '../prayer/today_screen.dart';
import '../qibla/qibla_screen.dart';
import '../quran/quran_home.dart';
import '../settings/settings_screen.dart';

/// Commands the keyboard sends to screens that are not part of the shell's own build.
class ShellCommands {
  /// Bumped by Cmd/Ctrl+F; the Quran tab opens search when it changes.
  static final openSearch = ValueNotifier<int>(0);
}

/// The five destinations behind the kit's floating tab bar. Each tab keeps its own page stack
/// while hidden.
class MuslimnShell extends StatefulWidget {
  const MuslimnShell({this.initialTab = 0, super.key});

  final int initialTab;

  @override
  State<MuslimnShell> createState() => _MuslimnShellState();
}

class _MuslimnShellState extends State<MuslimnShell> {
  static const _ids = ['today', 'quran', 'qibla', 'library', 'settings'];
  late String _tab = _ids[widget.initialTab];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final destinations = [
      _Destination(
        'today',
        l10n.tabToday,
        DeenIcons.sunHorizon,
        const TodayScreen(),
      ),
      _Destination(
        'quran',
        l10n.tabQuran,
        DeenIcons.bookOpenText,
        const QuranHome(),
      ),
      _Destination(
        'qibla',
        l10n.tabQibla,
        DeenIcons.qibla,
        const QiblaScreen(),
      ),
      _Destination(
        'library',
        l10n.tabLibrary,
        DeenIcons.scroll,
        const LibraryHome(),
      ),
      _Destination(
        'settings',
        l10n.tabSettings,
        DeenIcons.settings,
        const SettingsScreen(),
      ),
    ];
    // Each destination's page stack is built once and kept, in both layouts.
    final stacks = {
      for (final d in destinations)
        d.id: _stacks.putIfAbsent(
          d.id,
          () => MuslimnStack(label: d.label, root: d.root),
        ),
    };

    final body = context.form.wide
        ? _sidebar(context, destinations, stacks)
        : _tabs(destinations, stacks);
    // Cmd (macOS) or Ctrl (Windows): 1 to 5 pick a destination, F opens search.
    final bindings = <ShortcutActivator, VoidCallback>{};
    for (final meta in const [true, false]) {
      for (var i = 0; i < destinations.length; i++) {
        bindings[SingleActivator(
          LogicalKeyboardKey(LogicalKeyboardKey.digit1.keyId + i),
          meta: meta,
          control: !meta,
        )] = () =>
            setState(() => _tab = destinations[i].id);
      }
      bindings[SingleActivator(
        LogicalKeyboardKey.keyF,
        meta: meta,
        control: !meta,
      )] = () {
        setState(() => _tab = 'quran');
        ShellCommands.openSearch.value++;
      };
    }
    return CallbackShortcuts(
      bindings: bindings,
      child: Focus(autofocus: true, child: body),
    );
  }

  Widget _tabs(List<_Destination> destinations, Map<String, Widget> stacks) {
    return ui.TabView(
      label: 'Muslimn',
      value: _tab,
      onChange: (id) => setState(() => _tab = id),
      tabs: [
        for (final d in destinations)
          ui.Tab(
            id: d.id,
            label: d.label,
            icon: Icon(d.icon),
            content: stacks[d.id]!,
          ),
      ],
    );
  }

  final _stacks = <String, Widget>{};

  /// Mac, Windows and tablet windows: the kit's workspace with a sidebar (an icon rail when the
  /// person collapses it) instead of the phone's floating tab bar.
  Widget _sidebar(
    BuildContext context,
    List<_Destination> destinations,
    Map<String, Widget> stacks,
  ) {
    return ui.Scaffold(
      compact: false,
      glassSidebar: true,
      contentLabel: 'Muslimn',
      side: Builder(
        builder: (context) {
          final rail =
              ui.Scaffold.of(context).sideMode == ui.ScaffoldSideMode.rail;
          return ui.ScaffoldSide(
            leading: rail ? null : const _Brand(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final d in destinations)
                  ui.NavigationItem(
                    label: d.label,
                    icon: Icon(d.icon),
                    active: _tab == d.id,
                    compact: rail,
                    onSelect: () => setState(() => _tab = d.id),
                  ),
              ],
            ),
          );
        },
      ),
      renderViewport: (context, appBar, bottom) => IndexedStack(
        index: destinations.indexWhere((d) => d.id == _tab),
        children: [for (final d in destinations) stacks[d.id]!],
      ),
    );
  }
}

class _Destination {
  const _Destination(this.id, this.label, this.icon, this.root);

  final String id;
  final String label;
  final IconData icon;
  final Widget root;
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
    child: Text(context.l10n.appName, style: context.type.title),
  );
}
