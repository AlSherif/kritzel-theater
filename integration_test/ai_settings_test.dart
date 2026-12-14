// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/data/model_settings.dart';
import 'package:kritzel_theater/features/ai_access/data/open_router_client.dart';
import 'package:kritzel_theater/features/ai_access/data/secure_key_store.dart';
import 'package:kritzel_theater/features/ai_access/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/presentation/ai_providers.dart';
import 'package:material_ui/material_ui.dart';

/// The AI settings on a real device (iOS simulator, Android emulator) with the real secure
/// storage and a fake OpenRouter (no network): start screen → settings (parent gate) → AI →
/// paste a key → connected (label, limit, usage) → choose a model → disconnect. Screenshots
/// `ai-settings-<state>-<locale>` (disconnected, connected, models).
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// The fake OpenRouter: the key check and the model list; anything else fails the test.
  final requests = <String>[];
  final openRouter = MockClient((request) async {
    requests.add('${request.method} ${request.url.path}');
    return switch (request.url.path) {
      '/api/v1/key'
          when request.headers['Authorization'] ==
              'Bearer sk-or-v1-integration' =>
        http.Response(_keyJson, 200,
            headers: {'content-type': 'application/json'}),
      '/api/v1/models' => http.Response(_modelsJson, 200,
          headers: {'content-type': 'application/json'}),
      _ => http.Response('{"error":{"code":401,"message":"No"}}', 401),
    };
  });

  for (final locale in const [Locale('en'), Locale('de')]) {
    testWidgets(
        'pastes a key, chooses a model and disconnects in '
        '${locale.languageCode}', (tester) async {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final l10n = lookupAppLocalizations(locale);
      final language = locale.languageCode;
      final keys = SecureKeyStore();
      final models = ModelSettings();
      // Leave the device as other tests expect it: no key, the default model.
      await keys.delete();
      addTearDown(keys.delete);
      addTearDown(() => models.choose(AiModelSlot.vision, null));
      requests.clear();

      // Android can only capture the Flutter surface after converting it to an image; once per
      // test (a no-op on iOS).
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          openRouterClientProvider
              .overrideWithValue(OpenRouterClient(http: openRouter)),
        ],
        child: const KritzelTheaterApp(),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();
      // The parent gate: hold the button for 2 seconds.
      final hold = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('parentGateHold'))));
      for (var i = 0; i < 22; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await hold.up();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settingsAi')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.aiNotConnected), findsOneWidget);
      await binding.takeScreenshot('ai-settings-disconnected-$language');

      await tester.tap(find.byKey(const ValueKey('aiPasteKey')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('aiPasteKeyField')),
          '  sk-or-v1-integration  ');
      await tester.tap(find.byKey(const ValueKey('aiPasteKeyConfirm')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.aiConnected), findsOneWidget);
      expect(find.text(l10n.aiKeyLabel('Kritzel-Theater')), findsOneWidget);
      // The key went into the secure storage, trimmed.
      expect(await keys.read(), 'sk-or-v1-integration');
      await tester.pumpAndSettle();
      await binding.takeScreenshot('ai-settings-connected-$language');

      final choose = find.byKey(const ValueKey('aiChooseModel-vision'));
      await tester.ensureVisible(choose);
      await tester.pumpAndSettle();
      await tester.tap(choose);
      await tester.pumpAndSettle();
      final qwen =
          find.byKey(const ValueKey('aiModel-qwen/qwen3-vl-8b-instruct'));
      expect(qwen, findsOneWidget);
      expect(
          find.byKey(const ValueKey('aiModel-amazon/ergo-1.0')), findsNothing);
      await binding.takeScreenshot('ai-settings-models-$language');
      await tester.tap(qwen);
      await tester.pumpAndSettle();
      expect(find.text('Qwen: Qwen3 VL 8B Instruct'), findsOneWidget);
      expect(await models.modelFor(AiModelSlot.vision),
          'qwen/qwen3-vl-8b-instruct');

      final disconnect = find.byKey(const ValueKey('aiDisconnect'));
      await tester.ensureVisible(disconnect);
      await tester.pumpAndSettle();
      await tester.tap(disconnect);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('aiDisconnectConfirm')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.aiNotConnected), findsOneWidget);
      expect(await keys.read(), isNull);
      // Only the key check and the model list were asked; nothing else left the app.
      expect(requests.toSet(), {'GET /api/v1/key', 'GET /api/v1/models'});
    });
  }
}

const _keyJson = '{"data": {"label": "Kritzel-Theater", "limit": 5, '
    '"limit_remaining": 4.25, "usage": 0.75, "is_free_tier": false}}';

const _modelsJson = '{"data": ['
    '{"id": "google/gemini-3.1-flash-lite", "name": "Google: Gemini 3.1 Flash Lite", '
    '"architecture": {"input_modalities": ["text", "image"], "output_modalities": ["text"]}, '
    '"pricing": {"prompt": "0.00000025", "completion": "0.0000015", "image": "0.00000025"}, '
    '"supported_parameters": ["max_tokens", "response_format", "structured_outputs"]}, '
    '{"id": "qwen/qwen3-vl-8b-instruct", "name": "Qwen: Qwen3 VL 8B Instruct", '
    '"architecture": {"input_modalities": ["text", "image"], "output_modalities": ["text"]}, '
    '"pricing": {"prompt": "0.00000025", "completion": "0.00000075"}, '
    '"supported_parameters": ["max_tokens", "response_format", "structured_outputs"]}, '
    '{"id": "amazon/ergo-1.0", "name": "Amazon: Ergo 1.0", '
    '"architecture": {"input_modalities": ["text"], "output_modalities": ["text"]}, '
    '"pricing": {"prompt": "0.000001", "completion": "0.000003"}, '
    '"supported_parameters": ["max_tokens", "response_format", "structured_outputs"]}'
    ']}';
