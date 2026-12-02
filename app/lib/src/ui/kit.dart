import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import 'theme.dart';

/// The Feeef UI kit (`feeef_ui`) wired to Deen: the kit's theme and strings for the current
/// brightness and language, Deen's own type (Deen Sans, Amiri Quran), numerals and thin icons on
/// top. Sits once above the navigator, so routes and sheets inherit it.
class DeenKit extends StatelessWidget {
  const DeenKit({
    required this.brightness,
    required this.language,
    required this.arabicIndicDigits,
    required this.child,
    super.key,
  });

  final Brightness brightness;
  final DeenLang language;
  final bool arabicIndicDigits;
  final Widget child;

  /// Deen's look on the kit: the lab palette with Feeef green as the primary.
  static const config = ui.ThemeConfig(primary: Color(0xFF72CE5D));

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
            final theme = DeenThemeData(
              colors: DeenColors(tokens, brightness),
              lang: language,
              arabicIndicDigits: arabicIndicDigits,
            );
            return DeenTheme(
              data: theme,
              child: DefaultTextStyle(style: theme.type.body, child: child),
            );
          },
        ),
      ),
    );
  }
}

/// One tab's stack of pages. A page is any widget that builds a [ui.NavigationPage]; push it with
/// `context.push(page)`, go back with `context.pop()`.
class DeenStack extends StatefulWidget {
  const DeenStack({required this.label, required this.root, super.key});

  /// Accessible name of the stack.
  final String label;

  /// The first page: a widget that builds a [ui.NavigationPage].
  final Widget root;

  @override
  State<DeenStack> createState() => _DeenStackState();
}

class _DeenStackState extends State<DeenStack> {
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

extension DeenNavigation on BuildContext {
  /// Pushes [page] on the nearest [DeenStack].
  void push(Widget page) {
    final scope = dependOnInheritedWidgetOfExactType<_StackScope>();
    assert(scope != null, 'No DeenStack above this context');
    scope!.push(page);
  }

  /// Goes back one page of the nearest stack.
  void pop() => ui.NavigationStack.of(this).back();
}
