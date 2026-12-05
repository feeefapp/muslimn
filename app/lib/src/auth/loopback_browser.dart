import 'dart:async';
import 'dart:io';

import 'feeef_auth.dart';

/// Opens [url] in the system browser.
typedef UrlOpener = Future<void> Function(Uri url);

Future<void> openInSystemBrowser(Uri url) async {
  final (command, args) = Platform.isMacOS
      ? ('open', [url.toString()])
      : Platform.isWindows
      ? ('rundll32', ['url.dll,FileProtocolHandler', url.toString()])
      : ('xdg-open', [url.toString()]);
  await Process.start(command, args, mode: ProcessStartMode.detached);
}

/// The desktop sign-in browser (RFC 8252 loopback redirect): opens the system browser at the
/// authorize URL and waits on `http://127.0.0.1:<port>/callback` for the redirect, which carries the
/// `code` and `state`. The server lives only for one sign-in and answers a short "you can close this".
class LoopbackBrowser {
  LoopbackBrowser({
    this.port = 47862,
    this.opener = openInSystemBrowser,
    this.timeout = const Duration(minutes: 5),
  });

  /// Must match the redirect URI registered for the Feeef OAuth app.
  final int port;
  final UrlOpener opener;
  final Duration timeout;

  Uri get redirectUri => Uri.parse('http://127.0.0.1:$port/callback');

  /// An [AuthBrowser]: returns the callback URL, or null if nobody came back in time.
  Future<Uri?> call(Uri authorizeUrl, String callbackScheme) async {
    final HttpServer server;
    try {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    } on SocketException {
      throw const FeeefAuthException('another sign-in is already open');
    }
    final done = Completer<Uri?>();
    final sub = server.listen((request) async {
      if (request.uri.path != '/callback') {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }
      request.response
        ..headers.contentType = ContentType.html
        ..write(
          '<!doctype html><meta charset="utf-8"><title>Muslimn</title>'
          '<body style="font:16px system-ui;text-align:center;margin-top:20vh">'
          'Signed in. You can close this tab and go back to Muslimn.</body>',
        );
      await request.response.close();
      if (!done.isCompleted) done.complete(redirectUri.resolveUri(request.uri));
    });
    try {
      await opener(authorizeUrl);
      return await done.future.timeout(timeout, onTimeout: () => null);
    } finally {
      await sub.cancel();
      await server.close(force: true);
    }
  }
}
