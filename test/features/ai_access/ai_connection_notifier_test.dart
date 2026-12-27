// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/in_app_browser.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/model_settings.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_connection.dart';
import 'package:kritzel_theater/features/ai_access/gateway/presentation/ai_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

/// A browser that "signs in" by calling the callback like OpenRouter's redirect would.
class _CallbackBrowser extends InAppBrowser {
  _CallbackBrowser({this.redirect = true});

  final bool redirect;
  Uri? opened;
  var closed = 0;

  @override
  Future<bool> open(Uri url) async {
    opened = url;
    if (redirect) {
      unawaited(Future(() async {
        final callback = Uri.parse(url.queryParameters['callback_url']!)
            .replace(queryParameters: {
          'code': 'login-code',
          'state': url.queryParameters['state']!,
        });
        final client = HttpClient();
        try {
          await (await (await client.getUrl(callback)).close()).drain<void>();
        } finally {
          client.close(force: true);
        }
      }));
    }
    return true;
  }

  @override
  Future<void> close() async => closed++;
}

/// A browser that fails with an error (not an exception).
class _BrokenBrowser extends InAppBrowser {
  @override
  Future<bool> open(Uri url) async => throw StateError('broken');
}

/// The settings' connection state with the real service, a fake OpenRouter and a fake browser.
void main() {
  late List<http.Request> sent;
  late MemoryKeyStore keys;

  ProviderContainer container(
      {required InAppBrowser browser, int keyStatus = 200}) {
    sent = [];
    keys = MemoryKeyStore();
    final client = OpenAiCompatibleProvider(http: MockClient((request) async {
      sent.add(request);
      return switch (request.url.path) {
        '/api/v1/auth/keys' => http.Response(fixture('auth_keys.json'), 200),
        '/api/v1/key' => keyStatus == 200
            ? http.Response(fixture('key.json'), 200)
            : http.Response(fixture('error_401.json'), keyStatus),
        _ => http.Response('{}', 404),
      };
    }));
    final container = ProviderContainer(overrides: [
      aiProviderProvider.overrideWithValue(client),
      keyStoreProvider.overrideWithValue(keys),
      inAppBrowserProvider.overrideWithValue(browser),
      modelSettingsProvider.overrideWithValue(ModelSettings(
          defaults: () async => '{"vision": "google/gemini-3.1-flash-lite", '
              '"story": "google/gemini-3.1-flash-lite", '
              '"writer": "google/gemini-3.1-flash-lite"}')),
    ]);
    addTearDown(container.dispose);
    return container;
  }

  test(
      'whether an account is connected: read from the key store, nothing '
      'sent; read again after paste and disconnect (plan one-tap-story)',
      () async {
    final ref = container(browser: _CallbackBrowser(redirect: false));
    expect(await ref.read(aiAccountConnectedProvider.future), isFalse);
    expect(sent, isEmpty);
    final notifier = ref.read(aiConnectionProvider.notifier);
    expect(await notifier.pasteKey('sk-or-v1-pasted'), isNull);
    expect(await ref.read(aiAccountConnectedProvider.future), isTrue);
    await notifier.disconnect();
    expect(await ref.read(aiAccountConnectedProvider.future), isFalse);
  });

  test('a login exchanges the code, checks the key and stores it', () async {
    final browser = _CallbackBrowser();
    final ref = container(browser: browser);
    expect(await ref.read(aiConnectionProvider.future), isA<AiDisconnected>());
    final notifier = ref.read(aiConnectionProvider.notifier);
    final running = notifier.connectByLogin((ok) => ok ? 'ok' : 'failed');
    expect(ref.read(aiConnectionProvider).value, isA<AiWaitingForLogin>());
    expect(await running, isNull);

    final state = ref.read(aiConnectionProvider).value;
    expect(state, isA<AiConnected>());
    expect((state! as AiConnected).info!.label, 'Kritzel-Theater');
    expect(keys.key, 'sk-or-v1-placeholder-from-exchange');
    expect(sent.map((request) => request.url.path),
        ['/api/v1/auth/keys', '/api/v1/key']);
    final exchange = jsonDecode(sent.first.body) as Map<String, Object?>;
    expect(exchange['code'], 'login-code');
    expect(browser.closed, greaterThanOrEqualTo(1));
    expect(browser.opened!.queryParameters['limit'], '5');
  });

  test('cancel goes back to the state before and reports it', () async {
    final ref = container(browser: _CallbackBrowser(redirect: false));
    await ref.read(aiConnectionProvider.future);
    final notifier = ref.read(aiConnectionProvider.notifier);
    final running = notifier.connectByLogin((_) => '');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    notifier.cancelLogin();
    expect(
        await running,
        isA<LoginFailure>().having(
            (failure) => failure.reason, 'reason', LoginError.cancelled));
    expect(ref.read(aiConnectionProvider).value, isA<AiDisconnected>());
    expect(keys.key, isNull);
    expect(sent, isEmpty);
  });

  test('an error during the login also ends the waiting state', () async {
    final ref = container(browser: _BrokenBrowser());
    await ref.read(aiConnectionProvider.future);
    expect(
        await ref.read(aiConnectionProvider.notifier).connectByLogin((_) => ''),
        isA<StateError>());
    expect(ref.read(aiConnectionProvider).value, isA<AiDisconnected>());
  });

  test('paste and disconnect; a rejected key stores nothing', () async {
    final ref = container(browser: _CallbackBrowser(redirect: false));
    await ref.read(aiConnectionProvider.future);
    final notifier = ref.read(aiConnectionProvider.notifier);
    expect(await notifier.pasteKey(' sk-or-v1-pasted '), isNull);
    expect(keys.key, 'sk-or-v1-pasted');
    expect(ref.read(aiConnectionProvider).value, isA<AiConnected>());
    await notifier.disconnect();
    expect(keys.key, isNull);
    expect(ref.read(aiConnectionProvider).value, isA<AiDisconnected>());

    final rejecting =
        container(browser: _CallbackBrowser(redirect: false), keyStatus: 401);
    await rejecting.read(aiConnectionProvider.future);
    expect(
        await rejecting.read(aiConnectionProvider.notifier).pasteKey('sk-bad'),
        isA<AiInvalidKey>());
    expect(keys.key, isNull);
    expect(rejecting.read(aiConnectionProvider).value, isA<AiDisconnected>());
  });

  test(
      'the gateway from the providers refuses without consent and sends once '
      'it is given', () async {
    SharedPreferences.setMockInitialValues({});
    final ref = container(browser: _CallbackBrowser(redirect: false));
    keys.key = 'sk-stored';
    await expectLater(ref.read(aiGatewayProvider).complete(visionRequest()),
        throwsA(isA<AiNoConsent>()));
    expect(sent, isEmpty);

    await ref.read(aiConsentProvider.notifier).give();
    // The fake OpenRouter has no chat endpoint: the request went out and failed there (after
    // the public model list, read for the output mode: plan provider-port).
    await expectLater(ref.read(aiGatewayProvider).complete(visionRequest()),
        throwsA(isA<AiFailure>()));
    expect(sent.map((request) => request.url.path),
        ['/api/v1/models', '/api/v1/chat/completions']);

    await ref.read(aiConsentProvider.notifier).withdraw();
    await expectLater(ref.read(aiGatewayProvider).complete(visionRequest()),
        throwsA(isA<AiNoConsent>()));
    expect(sent, hasLength(2));
  });
}
