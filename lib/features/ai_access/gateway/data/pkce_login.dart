// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../domain/ai_connection.dart';
import '../domain/ai_failure.dart';

/// OpenRouter's login page.
final openRouterAuthUrl = Uri.parse('https://openrouter.ai/auth');

/// The OpenRouter login by OAuth PKCE with a localhost callback (ADR-0016 item 3): a verifier
/// and challenge per RFC 7636 (S256) and a random `state`; a server on the loopback addresses
/// (127.0.0.1, and ::1 on the same port when available) on a random port that lives only while
/// this one login waits and accepts one callback with the right `state`, then closes (a callback
/// with another `state` gets a failure page and is ignored); the auth page in the in-app
/// browser; the code exchanged for a key. The key is returned, not stored (the caller checks and
/// stores it).
final class PkceLogin {
  PkceLogin({
    required this.openBrowser,
    required this.exchange,
    required this.callbackPage,
    this.closeBrowser,
    this.timeout = const Duration(minutes: 10),
    Random? random,
  }) : _random = random ?? Random.secure();

  /// Opens the auth page in the in-app browser; false when no browser opened.
  final Future<bool> Function(Uri url) openBrowser;

  /// Closes the in-app browser where the platform allows it.
  final Future<void> Function()? closeBrowser;

  /// Exchanges the code and verifier for a key (`POST /auth/keys`).
  final Future<String> Function(String code, String verifier) exchange;

  /// The HTML the browser shows after the callback: [success] false when the login failed.
  final String Function(bool success) callbackPage;

  /// How long the login waits for the callback (OpenRouter's codes live 10 minutes).
  final Duration timeout;

  final Random _random;
  Completer<void>? _cancel;

  /// Whether a login is waiting.
  bool get isRunning => _cancel != null;

  /// Ends a waiting login with [LoginError.cancelled].
  void cancel() {
    final cancel = _cancel;
    if (cancel != null && !cancel.isCompleted) cancel.complete();
  }

  /// A PKCE code verifier from 32 random bytes (43 characters of base64url, RFC 7636 4.1).
  static String verifierFrom(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  /// The S256 challenge of [verifier] (RFC 7636 4.2).
  static String challengeFor(String verifier) => base64Url
      .encode(sha256.convert(ascii.encode(verifier)).bytes)
      .replaceAll('=', '');

  List<int> _bytes(int count) =>
      List<int>.generate(count, (_) => _random.nextInt(256));

  /// Runs one login and returns the new key. Throws a [LoginFailure], or an [AiFailure] when the
  /// exchange can't reach OpenRouter.
  Future<String> run(
      {String keyLabel = 'Kritzel-Theater', int limitUsd = 5}) async {
    if (_cancel != null) throw StateError('A login is already running');
    final cancel = _cancel = Completer<void>();
    final verifier = verifierFrom(_bytes(32));
    final state = verifierFrom(_bytes(16));
    final servers = <HttpServer>[];
    final callback = Completer<Uri>();
    var answered = false;
    var closed = false;

    Future<void> closeAll() async {
      if (closed) return;
      closed = true;
      for (final server in servers) {
        await server.close(force: true);
      }
      await closeBrowser?.call();
    }

    Future<void> answer(HttpRequest request) async {
      final response = request.response;
      if (answered || request.uri.path != '/callback') {
        response.statusCode = HttpStatus.notFound;
        await response.close();
        return;
      }
      final query = request.uri.queryParameters;
      if (query['state'] != state) {
        // Not our login (a stray or forged request): a failure page, nothing exchanged, and
        // the login keeps waiting for OpenRouter's redirect.
        response
          ..statusCode = HttpStatus.badRequest
          ..headers.contentType = ContentType.html
          ..headers.set(HttpHeaders.cacheControlHeader, 'no-store')
          ..write(callbackPage(false));
        await response.close();
        return;
      }
      answered = true;
      final success =
          (query['code'] ?? '').isNotEmpty && !query.containsKey('error');
      try {
        response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.html
          ..headers.set(HttpHeaders.cacheControlHeader, 'no-store')
          ..write(callbackPage(success));
        await response.close();
      } finally {
        // Only now: closing the servers must not cut the page off.
        callback.complete(request.uri);
      }
    }

    try {
      servers.add(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
      try {
        servers.add(await HttpServer.bind(
            InternetAddress.loopbackIPv6, servers.first.port,
            v6Only: true));
      } on SocketException {
        // No IPv6 loopback (or the port is taken there): 127.0.0.1 is enough.
      }
      for (final server in servers) {
        server.listen(
            (request) => unawaited(answer(request).catchError((_) {})),
            onError: (_) {});
      }
      final url = openRouterAuthUrl.replace(queryParameters: {
        'callback_url': 'http://localhost:${servers.first.port}/callback',
        'code_challenge': challengeFor(verifier),
        'code_challenge_method': 'S256',
        'key_label': keyLabel,
        'limit': '$limitUsd',
        'state': state,
      });
      if (!await openBrowser(url)) {
        throw const LoginFailure(LoginError.noBrowser);
      }
      final uri = await Future.any([
        callback.future,
        cancel.future
            .then<Uri>((_) => throw const LoginFailure(LoginError.cancelled)),
      ]).timeout(timeout,
          onTimeout: () => throw const LoginFailure(LoginError.timedOut));
      await closeAll();
      final query = uri.queryParameters;
      final code = query['code'];
      if (code == null || code.isEmpty || query.containsKey('error')) {
        throw const LoginFailure(LoginError.denied);
      }
      try {
        return await exchange(code, verifier);
      } on AiInvalidKey {
        throw const LoginFailure(LoginError.exchangeFailed);
      }
    } finally {
      await closeAll();
      _cancel = null;
    }
  }
}
