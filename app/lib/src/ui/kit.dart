import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:muslimn_design/muslimn_design.dart';

import 'theme.dart';

export 'backdrop.dart' show MuslimnGlow, MuslimnPage;

/// The Feeef UI kit (`feeef_ui`) wired to Muslimn: the kit's theme and strings for the current
/// brightness and language, Muslimn's own type (Deen Sans, Amiri Quran), numerals and thin icons on
/// top. Sits once above the navigator, so routes and sheets inherit it.
class MuslimnKit extends StatelessWidget {
  const MuslimnKit({
    required this.brightness,
    required this.language,
    required this.arabicIndicDigits,
    required this.child,
    super.key,
  });

  final Brightness brightness;
  final MuslimnLang language;
  final bool arabicIndicDigits;
  final Widget child;

  /// Muslimn's look on the kit: the lab palette with a deep blue as the primary (the kit tints its
  /// neutrals toward it, so blue runs through light and dark), set in Deen Sans.
  static const config = ui.ThemeConfig(
    fontFamily: MuslimnFonts.ui,
    primary: Color(0xFF2F6BEA),
  );

  /// The system status bar over a page of this brightness: transparent, with icons that contrast.
  static SystemUiOverlayStyle statusBar(Brightness brightness) {
    final light = brightness == Brightness.light;
    return SystemUiOverlayStyle(
      statusBarColor: const Color(0x00000000),
      statusBarIconBrightness: light ? Brightness.dark : Brightness.light,
      statusBarBrightness: light ? Brightness.light : Brightness.dark,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ui.ThemeProvider(
      config: config,
      brightness: brightness,
      child: ui.I18nProvider(
        locale: language.name,
        direction: Directionality.maybeOf(context),
        child: Builder(
          builder: (context) {
            final tokens = ui.ThemeProvider.of(context).colors;
            final theme = MuslimnThemeData(
              colors: MuslimnColors(tokens, brightness),
              lang: language,
              arabicIndicDigits: arabicIndicDigits,
            );
            return MuslimnTheme(
              data: theme,
              // Status-bar icons follow the theme (dark icons on the light wash, light on dark).
              // Today overrides this while its photo is on screen (`SkyBackdrop.overlay`).
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: statusBar(brightness),
                child: DefaultTextStyle(style: theme.type.body, child: child),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// One tab's stack of pages. A page is any widget that builds a [ui.NavigationPage]; push it with
/// `context.push(page)`, go back with `context.pop()`.
class MuslimnStack extends StatefulWidget {
  const MuslimnStack({required this.label, required this.root, super.key});

  /// Accessible name of the stack.
  final String label;

  /// The first page: a widget that builds a [ui.NavigationPage].
  final Widget root;

  @override
  State<MuslimnStack> createState() => _MuslimnStackState();
}

class _MuslimnStackState extends State<MuslimnStack> {
  final _path = ui.NavigationPath<Widget>();
  int _serial = 0;

  @override
  void dispose() {
    _path.dispose();
    super.dispose();
  }

  void _push(Widget page) =>
      _path.push(KeyedSubtree(key: ValueKey(_serial++), child: page));

  @override
  Widget build(BuildContext context) {
    return _StackScope(
      push: _push,
      child: ListenableBuilder(
        listenable: _path,
        builder: (context, _) => ui.NavigationStack(
          label: widget.label,
          onBack: _path.pop,
          children: [
            KeyedSubtree(key: const ValueKey('root'), child: widget.root),
            ..._path.path,
          ],
        ),
      ),
    );
  }
}

class _StackScope extends InheritedWidget {
  const _StackScope({required this.push, required super.child});

  final void Function(Widget page) push;

  @override
  bool updateShouldNotify(_StackScope old) => false;
}

extension MuslimnNavigation on BuildContext {
  /// Pushes [page] on the nearest [MuslimnStack].
  void push(Widget page) {
    final scope = dependOnInheritedWidgetOfExactType<_StackScope>();
    assert(scope != null, 'No MuslimnStack above this context');
    scope!.push(page);
  }

  /// Goes back one page of the nearest stack.
  void pop() => ui.NavigationStack.of(this).back();
}
