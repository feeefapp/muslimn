import 'package:flutter/services.dart';

/// Where "Open at login" stands.
enum LoginItemState {
  /// Not in the login items.
  off,

  /// Opens when the person logs in.
  on,

  /// Registered, but macOS waits for the person to allow it in System Settings, under Login Items.
  approval,

  /// This macOS cannot do it (before 13).
  unavailable;

  /// The switch shows on while the system still has the entry, approved or not.
  bool get checked => this == on || this == approval;

  static LoginItemState parse(Object? name) => switch (name) {
    'on' => on,
    'approval' => approval,
    'unavailable' => unavailable,
    _ => off,
  };
}

/// The macOS login item (`LoginItem.swift`), over the window's `muslimn/mac` channel. The system keeps
/// the list, so this reads it each time instead of remembering a value.
class LoginItem {
  const LoginItem({this.channel = const MethodChannel('muslimn/mac')});

  final MethodChannel channel;

  Future<LoginItemState> state() async {
    try {
      return LoginItemState.parse(
        await channel.invokeMethod<String>('loginItem'),
      );
    } on PlatformException {
      return LoginItemState.unavailable;
    } on MissingPluginException {
      return LoginItemState.unavailable;
    }
  }

  /// Turns it on or off and returns where it stands. Throws a [PlatformException] when macOS
  /// refuses.
  Future<LoginItemState> set(bool on) async => LoginItemState.parse(
    await channel.invokeMethod<String>('setLoginItem', on),
  );

  /// Opens System Settings at Login Items.
  Future<void> openSettings() => channel.invokeMethod<void>('openLoginItems');
}
