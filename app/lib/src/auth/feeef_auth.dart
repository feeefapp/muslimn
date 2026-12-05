import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../data/models.dart';

/// Opens the authorize URL for the user and returns the URL the browser was sent back to (the
/// redirect with `code` and `state`), or null if the user closed the window.
typedef AuthBrowser = Future<Uri?> Function(
  Uri authorizeUrl,
  String callbackScheme,
);

/// "Sign in with Feeef", optional. Nothing in Muslimn needs it: it only greets the user by name and
/// is the hook for features that need an account later (sync, AI through Feeef Cloud).
abstract interface class FeeefAuth {
  /// Whether this build knows a Feeef OAuth client. Builds without one hide the button.
  bool get available;

  /// Runs the sign-in. Returns the profile, or null when the user cancelled.
  Future<Profile?> signIn();

  /// A valid access token for calls that need the account (the AI answer), refreshed when it has
  /// expired; null when nobody is signed in or the grant is gone. Held in memory only.
  Future<String?> accessToken();

  /// Revokes the grant when online and forgets the tokens either way.
  Future<void> signOut();
}

class FeeefAuthException implements Exception {
  const FeeefAuthException(this.message);
  final String message;
  @override
  String toString() => 'FeeefAuthException: $message';
}

/// Authorization code with PKCE (S256) as a public client: no secret ships in the app.
///
/// Endpoints follow the Feeef developer OAuth contract: `GET {accounts}/oauth/authorize`,
/// `POST {api}/oauth/token`, `POST {api}/oauth/revoke`, and `GET {api}/users/auth` with the
/// access token for the profile (scope `auth`).
class PkceFeeefAuth implements FeeefAuth {
  PkceFeeefAuth({
    required this.clientId,
    required this.redirectUri,
    required this.browser,
    this.accountsUrl = 'https://accounts.feeef.org',
    this.apiUrl = 'https://api.feeef.org/v1',
    this.scope = 'auth ai.generate',
    Random? random,
  }) : _random = random ?? Random.secure();

  final String clientId;
  final Uri redirectUri;
  final AuthBrowser browser;
  final String accountsUrl;
  final String apiUrl;
  final String scope;
  final Random _random;

  String? _refreshToken;
  String? _accessToken;
  DateTime? _accessExpires;

  @override
  bool get available => clientId.isNotEmpty;

  static String _base64Url(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  String _token(int bytes) =>
      _base64Url(List<int>.generate(bytes, (_) => _random.nextInt(256)));

  /// The authorize URL for a fresh [state] and [verifier]; exposed for tests.
  Uri authorizeUrl({required String state, required String verifier}) {
    final challenge = _base64Url(sha256.convert(utf8.encode(verifier)).bytes);
    return Uri.parse('$accountsUrl/oauth/authorize').replace(
      queryParameters: {
        'client_id': clientId,
        'redirect_uri': redirectUri.toString(),
        'response_type': 'code',
        'scope': scope,
        'state': state,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
      },
    );
  }

  @override
  Future<Profile?> signIn() async {
    if (!available) {
      throw const FeeefAuthException('no OAuth client configured');
    }
    final state = _token(16);
    final verifier = _token(48);
    final callback = await browser(
      authorizeUrl(state: state, verifier: verifier),
      redirectUri.scheme,
    );
    if (callback == null) return null;
    final params = callback.queryParameters;
    if (params['error'] != null) {
      if (params['error'] == 'access_denied') return null;
      throw FeeefAuthException(params['error_description'] ?? params['error']!);
    }
    if (params['state'] != state) {
      throw const FeeefAuthException('state mismatch');
    }
    final code = params['code'];
    if (code == null || code.isEmpty) {
      throw const FeeefAuthException('no code in the callback');
    }

    final tokens = await _postForm('$apiUrl/oauth/token', {
      'grant_type': 'authorization_code',
      'code': code,
      'redirect_uri': redirectUri.toString(),
      'code_verifier': verifier,
      'client_id': clientId,
    });
    final access = tokens['access_token'] as String?;
    if (access == null) {
      throw const FeeefAuthException('the token answer had no access_token');
    }
    _remember(tokens);

    final auth = await _get('$apiUrl/users/auth', access);
    final user = auth['user'] as Map<String, dynamic>? ?? auth;
    // The tokens stay in memory only (never on disk): the profile greets the user and the access
    // token lets the Ask screen request an AI answer.
    return Profile.fromJson(user);
  }

  void _remember(Map<String, dynamic> tokens) {
    _accessToken = tokens['access_token'] as String?;
    _refreshToken = tokens['refresh_token'] as String? ?? _refreshToken;
    final seconds = tokens['expires_in'];
    _accessExpires = DateTime.now().add(
      Duration(seconds: seconds is int ? seconds : 3600),
    );
  }

  @override
  Future<String?> accessToken() async {
    final expires = _accessExpires;
    if (_accessToken != null &&
        expires != null &&
        expires.isAfter(DateTime.now().add(const Duration(seconds: 30)))) {
      return _accessToken;
    }
    final refresh = _refreshToken;
    if (refresh == null) return null;
    try {
      _remember(
        await _postForm('$apiUrl/oauth/token', {
          'grant_type': 'refresh_token',
          'refresh_token': refresh,
          'client_id': clientId,
        }),
      );
      return _accessToken;
    } on Object {
      _accessToken = null;
      _refreshToken = null;
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    final token = _refreshToken;
    _refreshToken = null;
    _accessToken = null;
    _accessExpires = null;
    if (token == null) return;
    try {
      await _postForm('$apiUrl/oauth/revoke', {
        'token': token,
        'client_id': clientId,
      });
    } on Object {
      // Offline sign-out still forgets the profile; the grant expires on its own.
    }
  }

  Future<Map<String, dynamic>> _postForm(
    String url,
    Map<String, String> body,
  ) => _send('POST', url, body: body);

  Future<Map<String, dynamic>> _get(String url, String bearer) =>
      _send('GET', url, bearer: bearer);

  Future<Map<String, dynamic>> _send(
    String method,
    String url, {
    Map<String, String>? body,
    String? bearer,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.openUrl(method, Uri.parse(url));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (bearer != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $bearer');
      }
      if (body != null) {
        request.headers.contentType = ContentType(
          'application',
          'x-www-form-urlencoded',
        );
        request.write(Uri(queryParameters: body).query);
      }
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      final text = await utf8.decodeStream(response);
      final decoded = text.isEmpty ? <String, dynamic>{} : jsonDecode(text);
      if (response.statusCode >= 400) {
        final description = decoded is Map
            ? (decoded['error_description'] ?? decoded['error'])
            : null;
        throw FeeefAuthException(
          '${response.statusCode}: ${description ?? 'request failed'}',
        );
      }
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } finally {
      client.close(force: true);
    }
  }
}

/// A build with no OAuth client: the button is hidden and nothing else changes.
class NoFeeefAuth implements FeeefAuth {
  const NoFeeefAuth();

  @override
  bool get available => false;

  @override
  Future<Profile?> signIn() async => null;

  @override
  Future<String?> accessToken() async => null;

  @override
  Future<void> signOut() async {}
}
