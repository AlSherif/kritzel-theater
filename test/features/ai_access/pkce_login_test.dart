// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/pkce_login.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_connection.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';

/// The OpenRouter login (ADR-0016 item 3), driven with real loopback HTTP requests; no network.
void main() {
  /// A GET like the browser's; returns status and body.
  Future<(int, String)> get(Uri url) async {
    final client = HttpClient();
    try {
      final response = await (await client.getUrl(url)).close();
      return (response.statusCode, await utf8.decodeStream(response));
    } finally {
      client.close(force: true);
    }
  }

  late Uri opened;
  late List<(String, String)> exchanged;
  late int closes;

  /// A login whose browser calls [onOpen] with the auth URL.
  PkceLogin login({
    FutureOr<void> Function(Uri url)? onOpen,
    Future<String> Function(String code, String verifier)? exchange,
    Duration timeout = const Duration(seconds: 10),
    bool browser = true,
  }) {
    exchanged = [];
    closes = 0;
    return PkceLogin(
      openBrowser: (url) async {
        opened = url;
        if (onOpen != null) unawaited(Future(() => onOpen(url)));
        return browser;
      },
      closeBrowser: () async => closes++,
      exchange: exchange ??
          (code, verifier) async {
            exchanged.add((code, verifier));
            return 'sk-or-v1-new';
          },
      callbackPage: (success) => success ? 'Connected' : 'Failed',
      timeout: timeout,
    );
  }

  Uri callbackOf(Uri auth, Map<String, String> query) =>
      Uri.parse(auth.queryParameters['callback_url']!)
          .replace(queryParameters: query);

  test('verifier and challenge follow RFC 7636 appendix B', () {
    const octets = [
      116, 24, 223, 180, 151, 153, 224, 37, 79, 250, 96, 125, 216, 173, //
      187, 186, 22, 212, 37, 77, 105, 214, 191, 240, 91, 88, 5, 88, 83,
      132, 141, 121,
    ];
    final verifier = PkceLogin.verifierFrom(octets);
    expect(verifier, 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk');
    expect(PkceLogin.challengeFor(verifier),
        'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM');
  });

  test('a login opens the auth page, takes the callback and exchanges the code',
      () async {
    late (int, String) page;
    final key = await login(onOpen: (auth) async {
      // Another path first (e.g. a favicon) gets a 404 and doesn't end the login.
      expect((await get(callbackOf(auth, {}).replace(path: '/favicon.ico'))).$1,
          404);
      page = await get(callbackOf(
          auth, {'code': 'the-code', 'state': auth.queryParameters['state']!}));
    }).run();

    expect(key, 'sk-or-v1-new');
    expect(page, (200, 'Connected'));
    expect(opened.origin, 'https://openrouter.ai');
    expect(opened.path, '/auth');
    final query = opened.queryParameters;
    expect(query['callback_url'],
        matches(RegExp(r'^http://localhost:\d+/callback$')));
    expect(query['code_challenge_method'], 'S256');
    expect(query['key_label'], 'Kritzel-Theater');
    expect(query['limit'], '5');
    expect(query['state'], hasLength(22));
    expect(query.containsKey('expiration'), isFalse);
    final (code, verifier) = exchanged.single;
    expect(code, 'the-code');
    expect(verifier, hasLength(43));
    expect(PkceLogin.challengeFor(verifier), query['code_challenge']);
    expect(closes, greaterThanOrEqualTo(1));

    // The server is gone: a second request fails.
    await expectLater(get(callbackOf(opened, {'code': 'again'})),
        throwsA(isA<SocketException>()));
  });

  test(
      'a wrong state is refused without an exchange; the real callback still '
      'works', () async {
    late (int, String) forged;
    late (int, String) missing;
    final key = await login(onOpen: (auth) async {
      forged = await get(callbackOf(auth, {'code': 'c', 'state': 'forged'}));
      missing = await get(callbackOf(auth, {'code': 'c'}));
      expect(exchanged, isEmpty);
      await get(callbackOf(
          auth, {'code': 'real', 'state': auth.queryParameters['state']!}));
    }).run();
    expect(forged, (400, 'Failed'));
    expect(missing, (400, 'Failed'));
    expect(exchanged.single.$1, 'real');
    expect(key, 'sk-or-v1-new');
  });

  test('only wrong-state callbacks: no exchange, the login times out',
      () async {
    final run = login(
        timeout: const Duration(milliseconds: 500),
        onOpen: (auth) async {
          await get(callbackOf(auth, {'code': 'c', 'state': 'forged'}));
        }).run();
    await expectLater(
        run,
        throwsA(isA<LoginFailure>().having(
            (failure) => failure.reason, 'reason', LoginError.timedOut)));
    expect(exchanged, isEmpty);
  });

  test('a callback without a code (declined) is denied', () async {
    final run = login(onOpen: (auth) async {
      await get(callbackOf(auth, {
        'error': 'access_denied',
        'state': auth.queryParameters['state']!,
      }));
    }).run();
    await expectLater(
        run,
        throwsA(isA<LoginFailure>()
            .having((failure) => failure.reason, 'reason', LoginError.denied)));
    expect(exchanged, isEmpty);
  });

  test('no callback in time is a timeout, and the server closes', () async {
    final run = login(timeout: const Duration(milliseconds: 300)).run();
    await expectLater(
        run,
        throwsA(isA<LoginFailure>().having(
            (failure) => failure.reason, 'reason', LoginError.timedOut)));
    await expectLater(get(callbackOf(opened, {'code': 'late'})),
        throwsA(isA<SocketException>()));
  });

  test('cancel ends a waiting login', () async {
    final pending = login();
    final run = pending.run();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(pending.isRunning, isTrue);
    pending.cancel();
    await expectLater(
        run,
        throwsA(isA<LoginFailure>().having(
            (failure) => failure.reason, 'reason', LoginError.cancelled)));
    expect(pending.isRunning, isFalse);
  });

  test('a refused exchange is a failed login; offline passes through',
      () async {
    Future<void> callBack(Uri auth) => get(callbackOf(
        auth, {'code': 'c', 'state': auth.queryParameters['state']!}));
    await expectLater(
        login(
            onOpen: callBack,
            exchange: (_, __) async => throw const AiInvalidKey()).run(),
        throwsA(isA<LoginFailure>().having(
            (failure) => failure.reason, 'reason', LoginError.exchangeFailed)));
    await expectLater(
        login(
            onOpen: callBack,
            exchange: (_, __) async => throw const AiOffline()).run(),
        throwsA(isA<AiOffline>()));
  });

  test('no browser ends the login at once', () async {
    await expectLater(
        login(browser: false).run(),
        throwsA(isA<LoginFailure>().having(
            (failure) => failure.reason, 'reason', LoginError.noBrowser)));
  });
}
