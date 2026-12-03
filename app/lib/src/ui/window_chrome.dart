import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'theme.dart';

/// Tells the desktop window the page colour, so the title bar is the same sheet as the app (macOS: the
/// transparent title bar; Windows 11: the caption and border colour). Native side: `MainFlutterWindow.swift`
/// (`setChrome` on `muslimn/mac`) and `flutter_window.cpp` (`muslimn/window`). A no-op elsewhere.
class WindowChrome extends StatefulWidget {
  const WindowChrome({required this.child, super.key});

  final Widget child;

  @override
  State<WindowChrome> createState() => _WindowChromeState();
}

class _WindowChromeState extends State<WindowChrome> {
  static const _mac = MethodChannel('muslimn/mac');
  static const _windows = MethodChannel('muslimn/window');
  int? _sent;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!Platform.isMacOS && !Platform.isWindows) return;
    final colors = context.colors;
    final argb = colors.ground.toARGB32();
    if (argb == _sent) return;
    _sent = argb;
    final channel = Platform.isMacOS ? _mac : _windows;
    // Not awaited: a missing native handler (tests, an older runner) must never break the app.
    channel
        .invokeMethod<void>('setChrome', {'color': argb, 'dark': colors.isDark})
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
