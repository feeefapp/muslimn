import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../app/services.dart';
import '../data/settings.dart';
import 'title.dart';

/// Runs the macOS menu bar item. The native side owns the `NSStatusItem` and the popover; this
/// side decides what the item says and when, from the same settings and the same prayer core as
/// the main window.
///
/// It lives in its own Flutter engine (entry point `menuBarMain`), which keeps running when the
/// main window is closed, so the countdown never stops. No frame is needed for that: a timer
/// computes the title and sends it to the native side.
class MenuBarHost {
  MenuBarHost({required this.services, MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'muslimn/menubar';

  final Services services;
  final MethodChannel _channel;

  /// Bumps each time the panel opens, so it starts from the current minute.
  final ValueNotifier<int> opened = ValueNotifier(0);

  /// Where the panel's arrow points, from the window's left edge: the native side sends it with
  /// `opened`, since only it knows where the menu bar icon is.
  final ValueNotifier<double?> anchorX = ValueNotifier(null);

  Timer? _timer;

  /// Starts answering the native side and updating the item once a minute.
  Future<void> start() async {
    _channel.setMethodCallHandler(_onCall);
    await refresh();
    _schedule();
  }

  void dispose() {
    _timer?.cancel();
    _channel.setMethodCallHandler(null);
    opened.dispose();
    anchorX.dispose();
  }

  Future<void> openApp() => _channel.invokeMethod<void>('openApp');

  Future<void> quit() => _channel.invokeMethod<void>('quit');

  Future<Object?> _onCall(MethodCall call) async {
    switch (call.method) {
      case 'opened':
        final args = call.arguments;
        anchorX.value = args is Map
            ? (args['anchorX'] as num?)?.toDouble()
            : null;
        await refresh();
        opened.value++;
      case 'reload':
      case 'closed':
        await refresh();
    }
    return null;
  }

  /// Reads the saved settings again and tells the native side what to show.
  Future<void> refresh() async {
    final settings = services.settings;
    await settings.reload();
    final shown = settings.menuBarCountdown
        ? menuBarTitle(
            settings: settings,
            prayer: services.prayer,
            now: services.now(),
            device: PlatformDispatcher.instance.locale,
          )
        : null;
    await _channel.invokeMethod<void>('apply', {
      'visible': settings.menuBar,
      'title': shown?.title ?? '',
      'tooltip': shown?.tooltip ?? '',
      'hideDock': settings.hideDockIcon,
      'appearance': switch (settings.theme) {
        ThemeChoice.light => 'light',
        ThemeChoice.dark => 'dark',
        ThemeChoice.system => 'system',
      },
    });
  }

  void _schedule() {
    _timer?.cancel();
    // A second past the minute, so the countdown has already ticked over.
    final wait = Duration(seconds: 61 - services.now().second);
    _timer = Timer(wait, () {
      unawaited(refresh());
      _schedule();
    });
  }
}
