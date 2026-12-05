import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muslimn/src/auth/feeef_auth.dart';
import 'package:muslimn/src/auth/loopback_browser.dart';

/// A stand-in for the Feeef token and profile endpoints.
class _FakeFeeef {
  late final HttpServer server;
  final grants = <Map<String, String>>[];
  int tokens = 0;

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) async {
      Future<void> send(Object body) async {
        r.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(body));
        await r.response.close();
      }

      if (r.uri.path == '/oauth/token') {
        final form = Uri.splitQueryString(await utf8.decodeStream(r));
        grants.add(form);
        tokens++;
        await send({
          'access_token': 'access-$tokens',
          'refresh_token': 'refresh-$tokens',
          'expires_in': tokens == 1 ? 1 : 3600,
        });
      } else if (r.uri.path == '/users/auth') {
        await send({
          'user': {'name': 'Amina Benali', 'email': 'amina@example.com'},
        });
      } else {
        r.response.statusCode = 404;
        await r.response.close();
      }
    });
  }

  String get api => 'http://127.0.0.1:${server.port}';
}

void main() {
  test(
    'desktop sign-in: loopback redirect, PKCE exchange, then a refreshed token',
    () async {
      final feeef = _FakeFeeef();
      await feeef.start();
      addTearDown(() => feeef.server.close(force: true));

      Uri? opened;
      final browser = LoopbackBrowser(
        port: 47963,
        opener: (url) async {
          opened = url;
          // The "browser": the person approves and Feeef redirects to the loopback address.
          final back = Uri.parse('http://127.0.0.1:47963/callback').replace(
            queryParameters: {
              'code': 'the-code',
              'state': url.queryParameters['state']!,
            },
          );
          final client = HttpClient();
          final res = await (await client.getUrl(back)).close();
          await res.drain<void>();
          client.close();
        },
      );
      final auth = PkceFeeefAuth(
        clientId: 'client-1',
        redirectUri: browser.redirectUri,
        browser: browser.call,
        accountsUrl: 'https://accounts.example',
        apiUrl: feeef.api,
      );

      final profile = await auth.signIn();
      expect(profile?.name, 'Amina Benali');
      expect(opened!.queryParameters['code_challenge_method'], 'S256');
      expect(opened!.queryParameters['scope'], 'auth ai.generate');
      expect(
        opened!.queryParameters['redirect_uri'],
        'http://127.0.0.1:47963/callback',
      );
      expect(feeef.grants.first['code'], 'the-code');
      expect(feeef.grants.first['code_verifier'], isNotEmpty);
      expect(feeef.grants.first.containsKey('client_secret'), isFalse);

      // The first access token lives 1 s: the next call refreshes it.
      expect(await auth.accessToken(), 'access-2');
      expect(feeef.grants.last['grant_type'], 'refresh_token');
      expect(feeef.grants.last['refresh_token'], 'refresh-1');
      expect(
        await auth.accessToken(),
        'access-2',
      ); // still valid: no new request
      expect(feeef.tokens, 2);

      await auth.signOut();
      expect(await auth.accessToken(), isNull);
    },
  );

  test(
    'nobody comes back: the sign-in ends with null and frees the port',
    () async {
      final browser = LoopbackBrowser(
        port: 47964,
        opener: (_) async {},
        timeout: const Duration(milliseconds: 100),
      );
      expect(
        await browser.call(Uri.parse('https://x.example'), 'http'),
        isNull,
      );
      final again = await HttpServer.bind(InternetAddress.loopbackIPv4, 47964);
      await again.close();
    },
  );
}
