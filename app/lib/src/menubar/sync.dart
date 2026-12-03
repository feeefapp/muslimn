import 'dart:async';

import 'package:flutter/services.dart';

import '../data/settings.dart';

/// Tells the macOS menu bar engine to read the settings again after this window saves a change.
class MenuBarSync {
  MenuBarSync(this._settings, {MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('muslimn/mac');

  final Settings _settings;
  final MethodChannel _channel;
  Timer? _debounce;

  void start() => _settings.addListener(_changed);

  void dispose() {
    _settings.removeListener(_changed);
    _debounce?.cancel();
  }

  // `Settings` notifies before the write finishes; wait a moment so the other engine reads the
  // saved value, not the old one.
  void _changed() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      unawaited(
        _channel
            .invokeMethod<void>('settingsChanged')
            .catchError((Object _) {}),
      );
    });
  }
}
