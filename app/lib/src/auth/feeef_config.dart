import 'dart:io';

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

import 'feeef_auth.dart';
import 'loopback_browser.dart';

/// Which Feeef the app signs in to. The OAuth client is public (PKCE, no secret). It is registered
/// on the beta developer console; build with `--dart-define=MUSLIMN_FEEEF_ACCOUNTS=...` and
/// `MUSLIMN_FEEEF_API=...` plus the production client id once the backend ships there.
abstract final class FeeefConfig {
  static const clientId = String.fromEnvironment(
    'MUSLIMN_FEEEF_CLIENT_ID',
    defaultValue: 'jv17wp01vbqzfs5llg0s8juu',
  );
  static const accounts = String.fromEnvironment(
    'MUSLIMN_FEEEF_ACCOUNTS',
    defaultValue: 'https://accounts.beta.feeef.org',
  );
  static const api = String.fromEnvironment(
    'MUSLIMN_FEEEF_API',
    defaultValue: 'https://api.beta.feeef.org/v1',
  );

  /// Desktop signs in through a loopback redirect, iOS and Android through the system's web
  /// authentication session with the `muslimn://auth/callback` redirect.
  static FeeefAuth auth() {
    if (clientId.isEmpty) return const NoFeeefAuth();
    if (Platform.isIOS || Platform.isAndroid) {
      return PkceFeeefAuth(
        clientId: clientId,
        redirectUri: Uri.parse('muslimn://auth/callback'),
        browser: _mobileBrowser,
        accountsUrl: accounts,
        apiUrl: api,
      );
    }
    if (!(Platform.isMacOS || Platform.isWindows || Platform.isLinux)) {
      return const NoFeeefAuth();
    }
    final browser = LoopbackBrowser();
    return PkceFeeefAuth(
      clientId: clientId,
      redirectUri: browser.redirectUri,
      browser: browser.call,
      accountsUrl: accounts,
      apiUrl: api,
    );
  }

  static Future<Uri?> _mobileBrowser(Uri url, String scheme) async {
    try {
      final back = await FlutterWebAuth2.authenticate(
        url: url.toString(),
        callbackUrlScheme: scheme,
      );
      return Uri.parse(back);
    } on PlatformException catch (e) {
      if (e.code == 'CANCELED') return null; // the person closed the sheet
      rethrow;
    }
  }
}
