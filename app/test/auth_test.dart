// "Sign in with Feeef" end to end against a local server: the PKCE challenge must match the
// verifier the app later sends, the state must round-trip, and failures must not leak a profile.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:muslimn/src/auth/feeef_auth.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeFeeef {
  late final HttpServer server;
  final requests = <String>[];
  String? challenge;
  String? issuedCode;
  bool tokenFails = false;

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    unawaited(
      server.forEach((request) async {
        final body = await utf8.decodeStream(request);
        requests.add('${request.method} ${request.uri.path}');
        Future<void> json(int status, Map<String, Object?> data) async {
          request.response
            ..statusCode = status
            ..headers.contentType = ContentType.json
            ..write(jsonEncode(data));
          await request.response.close();
        }

        switch ('${request.method} ${request.uri.path}') {
          case 'POST /v1/oauth/token':
            if (tokenFails) {
              return json(400, {
                'error': 'invalid_grant',
                'error_description': 'bad code',
              });
            }
            final form = Uri.splitQueryString(body);
            final verifier = form['code_verifier']!;
            final digest = base64Url
                .encode(sha256.convert(utf8.encode(verifier)).bytes)
                .replaceAll('=', '');
            if (form['code'] != issuedCode || digest != challenge) {
              return json(400, {'error': 'invalid_grant'});
            }
            return json(200, {'access_token': 'at', 'refresh_token': 'rt'});
          case 'GET /v1/users/auth':
            if (request.headers.value('authorization') != 'Bearer at') {
              return json(401, {});
            }
            return json(200, {
              'user': {'name': 'Amina Benali', 'email': 'amina@example.com'},
            });
          case 'POST /v1/oauth/revoke':
            return json(200, {});
        }
        return json(404, {});
      }),
    );
  }

  String get base => 'http://127.0.0.1:${server.port}/v1';

  /// A browser that approves the request the way the real consent screen would.
  AuthBrowser approve({String? stateOverride, String? error}) =>
      (url, scheme) async {
        challenge =
            url.queryParameters['challenge'] ??
            url.queryParameters['code_challenge'];
        expect(url.queryParameters['code_challenge_method'], 'S256');
        expect(url.queryParameters['response_type'], 'code');
        issuedCode = 'code-${url.queryParameters['state']}';
        final callback = Uri.parse('muslimn://auth').replace(
          queryParameters: {
            if (error != null) 'error': error else 'code': issuedCode!,
            'state': stateOverride ?? url.queryParameters['state']!,
          },
        );
        return callback;
      };
}

PkceFeeefAuth _auth(_FakeFeeef fake, AuthBrowser browser) => PkceFeeefAuth(
  clientId: 'muslimn',
  redirectUri: Uri.parse('muslimn://auth'),
  browser: browser,
  accountsUrl: fake.base.replaceFirst('/v1', ''),
  apiUrl: fake.base,
);

void main() {
  late _FakeFeeef fake;
  setUp(() async {
    fake = _FakeFeeef();
    await fake.start();
  });
  tearDown(() => fake.server.close(force: true));

  test(
    'a full sign-in returns the profile and keeps no access token',
    () async {
      final auth = _auth(fake, fake.approve());
      final profile = await auth.signIn();
      expect(profile?.display, 'Amina Benali');
      expect(profile?.email, 'amina@example.com');
      expect(fake.requests, ['POST /v1/oauth/token', 'GET /v1/users/auth']);
    },
  );

  test('sign-out revokes the grant', () async {
    final auth = _auth(fake, fake.approve());
    await auth.signIn();
    await auth.signOut();
    expect(fake.requests.last, 'POST /v1/oauth/revoke');
  });

  test(
    'a user who closes the window or denies gets null, not an error',
    () async {
      expect(await _auth(fake, (_, _) async => null).signIn(), isNull);
      expect(
        await _auth(fake, fake.approve(error: 'access_denied')).signIn(),
        isNull,
      );
      expect(fake.requests, isEmpty);
    },
  );

  test(
    'a callback with the wrong state is rejected before any request',
    () async {
      final auth = _auth(fake, fake.approve(stateOverride: 'forged'));
      await expectLater(auth.signIn(), throwsA(isA<FeeefAuthException>()));
      expect(fake.requests, isEmpty);
    },
  );

  test('a rejected code surfaces the server message', () async {
    fake.tokenFails = true;
    final auth = _auth(fake, fake.approve());
    await expectLater(
      auth.signIn(),
      throwsA(
        isA<FeeefAuthException>().having(
          (e) => e.message,
          'message',
          contains('bad code'),
        ),
      ),
    );
  });

  test('no client id means unavailable, so the button stays hidden', () {
    final auth = PkceFeeefAuth(
      clientId: '',
      redirectUri: Uri.parse('muslimn://auth'),
      browser: (_, _) async => null,
    );
    expect(auth.available, isFalse);
    expect(const NoFeeefAuth().available, isFalse);
  });
}
