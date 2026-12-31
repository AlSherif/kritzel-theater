// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/consent_store.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/cost_gate_prefs.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/model_settings.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/provider_settings.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/secure_key_store.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/cost_gate.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_provider_definition.dart';
import 'package:kritzel_theater/features/ai_access/gateway/presentation/ai_providers.dart';
import 'package:material_ui/material_ui.dart';

import 'support/quiet_hints.dart';
import 'support/typing.dart';
import 'support/look_finders.dart';
import 'support/start_app.dart';
import 'support/parent_gate.dart';

/// The AI settings on a real device (iOS simulator, Android emulator) with the real secure
/// storage, the real preferences and a fake OpenRouter (no network): start screen → settings
/// (parent gate) → AI → paste a key → the consent → agree → connected (label, limit, usage) and
/// consent given → choose a model (and a writer model, plan writer-slot) → withdraw the consent →
/// disconnect. Then the send notice in a
/// test harness (no consumer yet). The cost gate: switched on with a tiny daily limit, a paid
/// send asks for the parent gate. Screenshots `ai-settings-<state>-<locale>` (disconnected,
/// connected, models), `ai-consent-<locale>`, `ai-send-notice-<locale>`, `ai-cost-gate-<locale>`
/// and `ai-cost-gate-send-<locale>`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();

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

  /// Pumps until [finder] shows; fails with a clear message after [limit] of real time. The
  /// consent is written through a platform channel that `pumpAndSettle` doesn't wait for.
  Future<void> waitFor(WidgetTester tester, Finder finder, String what,
      {Duration limit = const Duration(seconds: 20)}) async {
    final clock = Stopwatch()..start();
    while (finder.evaluate().isEmpty && clock.elapsed < limit) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
    if (finder.evaluate().isEmpty) fail('$what did not show within $limit');
    await tester.pumpAndSettle();
  }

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
      final consent = ConsentStore(provider: openRouterOwnId);
      // Leave the device as other tests expect it: no key, the default model, no consent.
      await keys.delete();
      await consent.withdraw();
      addTearDown(keys.delete);
      addTearDown(consent.withdraw);
      // And the way back at its default (Kritzel AI in the store build; plan kritzel-ai-provider).
      addTearDown(() => ProviderSettings().choose(null));
      addTearDown(() => models.choose(AiModelSlot.vision, null));
      addTearDown(() => models.choose(AiModelSlot.writer, null));
      await models.setShowUnmeasuredFree(false);
      addTearDown(() => models.setShowUnmeasuredFree(false));
      requests.clear();

      // Android can only capture the Flutter surface after converting it to an image; once per
      // test (a no-op on iOS).
      await binding.convertFlutterSurfaceToImage();
      await pumpKritzelApp(tester, overrides: [
        aiProviderProvider
            .overrideWithValue(OpenAiCompatibleProvider(http: openRouter)),
      ]);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();
      // The parent gate: answer its question.
      await passParentGate(tester);
      await tester.pumpAndSettle();
      // below the fold of a tablet held sideways: the hub scrolls
      await tester.ensureVisible(find.byKey(const ValueKey('settingsAi')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settingsAi')));
      await tester.pumpAndSettle();
      // The store build opens on Kritzel AI without an own key: choose the own account.
      final own = find.byKey(const ValueKey('aiWay-openrouter-own'));
      await waitFor(tester, own, 'the way choice');
      await tester.tap(own);
      await tester.pumpAndSettle();
      // The connection is read from the secure storage first.
      await waitFor(tester, shown(l10n.aiNotConnected),
          '"not connected" when the AI settings open');
      expect(shown(l10n.aiNotConnected), findsOneWidget);
      await binding.takeScreenshot('ai-settings-disconnected-$language');

      // the longer German texts put the paste button below a phone's fold
      await tester.ensureVisible(find.byKey(const ValueKey('aiPasteKey')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('aiPasteKey')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('aiPasteKeyField')),
          '  sk-or-v1-integration  ');
      // With the keyboard up on a tablet held sideways the dialog scrolls, and it moves
      // while the keyboard's insets still arrive: tap once the confirm is in reach.
      final confirm = find.byKey(const ValueKey('aiPasteKeyConfirm'));
      final reach = Stopwatch()..start();
      while (true) {
        await tester.ensureVisible(confirm);
        await tester.pump(const Duration(milliseconds: 100));
        if (confirm.hitTestable().evaluate().isNotEmpty) break;
        if (reach.elapsed > const Duration(seconds: 20)) {
          fail('the key dialog\'s confirm never came in reach');
        }
      }
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      // Right after connecting: the consent, in short points.
      await waitFor(tester, find.byKey(const ValueKey('aiConsentDialog')),
          'the consent dialog after connecting');
      expect(saying(l10n.aiConsentTitle), findsWidgets);
      await binding.takeScreenshot('ai-consent-$language');
      final agree = find.byKey(const ValueKey('aiConsentAgree'));
      await tester.ensureVisible(agree);
      await tester.pumpAndSettle();
      await tester.tap(agree);
      await tester.pumpAndSettle();
      final given = find.byKey(const ValueKey('aiConsent-given'));
      await waitFor(tester, given, 'the consent card "given" after agreeing');
      expect(await consent.hasCurrentConsent(), isTrue);
      await tester.ensureVisible(given);
      await tester.pumpAndSettle();
      expect(given, findsOneWidget);
      await tester.ensureVisible(shown(l10n.aiConnected));
      await tester.pumpAndSettle();
      expect(shown(l10n.aiConnected), findsOneWidget);
      expect(shown(l10n.aiKeyLabel('Kritzel-Theater')), findsOneWidget);
      // The key went into the secure storage, trimmed.
      expect(await keys.read(), 'sk-or-v1-integration');
      await tester.pumpAndSettle();
      await binding.takeScreenshot('ai-settings-connected-$language');

      // The bundled default: Muse Ember 1.1 (owner, 2026-12-16), with its price.
      await tester.ensureVisible(find.byKey(const ValueKey('aiSlot-vision')));
      await tester.pumpAndSettle();
      Finder inSlot(String slot, Finder finder) => find.descendant(
          of: find.byKey(ValueKey('aiSlot-$slot')), matching: finder);
      expect(inSlot('vision', shown('Meta: Muse Ember 1.1')), findsOneWidget);
      // The story slot's bundled default too (plan script-author, Decision 6).
      await tester.ensureVisible(find.byKey(const ValueKey('aiSlot-story')));
      await tester.pumpAndSettle();
      expect(inSlot('story', shown('Meta: Muse Ember 1.1')), findsOneWidget);
      expect(inSlot('story', shown(l10n.aiSlotStory)), findsOneWidget);
      // The writer's row above it (plan writer-slot): Gemini 3.8 Flash by default; the parent
      // picks the cheaper Muse Ember 1.1 for the writing alone.
      final writerRow = find.byKey(const ValueKey('aiSlot-writer'));
      await tester.ensureVisible(writerRow);
      await tester.pumpAndSettle();
      expect(inSlot('writer', shown(l10n.aiSlotWriter)), findsOneWidget);
      expect(
          inSlot('writer', shown('Google: Gemini 3.8 Flash')), findsOneWidget);
      expect(
          tester.getTopLeft(writerRow).dy,
          lessThan(tester
              .getTopLeft(find.byKey(const ValueKey('aiSlot-story')))
              .dy));
      final chooseWriter = find.byKey(const ValueKey('aiChooseModel-writer'));
      await tester.ensureVisible(chooseWriter);
      await tester.pumpAndSettle();
      await tester.tap(chooseWriter);
      await tester.pumpAndSettle();
      final writerPick =
          find.byKey(const ValueKey('aiModel-meta/muse-ember-1.1'));
      await waitFor(tester, writerPick, 'the writer\'s picker');
      expect(find.byKey(const ValueKey('aiModel-google/gemini-3.8-flash')),
          findsOneWidget);
      await binding.takeScreenshot('ai-settings-writer-models-$language');
      await tester.tap(writerPick);
      await tester.pumpAndSettle();
      await waitFor(tester, inSlot('writer', shown('Meta: Muse Ember 1.1')),
          'the writer\'s new model in its row');
      expect(await models.modelFor(AiModelSlot.writer), 'meta/muse-ember-1.1');
      expect(await models.modelFor(AiModelSlot.story), 'meta/muse-ember-1.1');

      final choose = find.byKey(const ValueKey('aiChooseModel-vision'));
      await tester.ensureVisible(choose);
      await tester.pumpAndSettle();
      await tester.tap(choose);
      await tester.pumpAndSettle();
      // Only the measured models of models.json (plan provider-port), recommended first: the
      // free variant (shown as free), the default, Claude Haiku 5.5.
      final free =
          find.byKey(const ValueKey('aiModel-meta/muse-ember-1.1:free'));
      final paid = find.byKey(const ValueKey('aiModel-meta/muse-ember-1.1'));
      final haiku =
          find.byKey(const ValueKey('aiModel-anthropic/claude-haiku-5.5'));
      expect(tester.getTopLeft(free).dy, lessThan(tester.getTopLeft(paid).dy));
      expect(tester.getTopLeft(paid).dy, lessThan(tester.getTopLeft(haiku).dy));
      expect(
          find.descendant(
              of: free, matching: find.textContaining(l10n.aiPriceFree)),
          findsOneWidget);
      for (final id in [
        'amazon/ergo-1.0',
        'qwen/qwen3-vl-8b-instruct',
        'google/gemma-4-31b-it:free',
      ]) {
        expect(find.byKey(ValueKey('aiModel-$id')), findsNothing, reason: id);
      }
      expect(find.byKey(const ValueKey('aiUnmeasuredWarning')), findsNothing);
      await binding.takeScreenshot('ai-settings-models-$language');
      await tester.tap(haiku);
      await tester.pumpAndSettle();
      expect(shown('Anthropic: Claude Haiku 5.5'), findsOneWidget);
      expect(await models.modelFor(AiModelSlot.vision),
          'anthropic/claude-haiku-5.5');

      // The parent's switch shows the unmeasured free models under a warning.
      final showFree = find.byKey(const ValueKey('aiShowUnmeasuredFree'));
      await tester.ensureVisible(showFree);
      await tester.pumpAndSettle();
      await tester.tap(showFree);
      await tester.pumpAndSettle();
      expect(await models.showUnmeasuredFree(), isTrue);
      await tester.ensureVisible(choose);
      await tester.pumpAndSettle();
      await tester.tap(choose);
      await tester.pumpAndSettle();
      final list = find.descendant(
          of: find.byKey(const ValueKey('aiModelList')),
          matching: find.byType(Scrollable));
      final gemma =
          find.byKey(const ValueKey('aiModel-google/gemma-4-31b-it:free'));
      await tester.scrollUntilVisible(gemma, 80, scrollable: list);
      await tester.pumpAndSettle();
      expect(shown(l10n.aiUnmeasuredWarning), findsOneWidget);
      expect(
          find.descendant(of: gemma, matching: shown(l10n.aiModelUnmeasured)),
          findsOneWidget);
      expect(find.byKey(const ValueKey('aiModel-qwen/qwen3-vl-8b-instruct')),
          findsNothing);
      await binding.takeScreenshot('ai-settings-unmeasured-free-$language');
      // `pageBack` looks for the tooltip 'Back', which reads 'Zurück' in German.
      await goBack(tester);
      await tester.pumpAndSettle();

      // Withdraw the consent: the key stays, nothing can be sent. The button shows once the
      // consent card read the stored consent (a platform channel; slow on a busy emulator).
      final withdraw = find.byKey(const ValueKey('aiConsentWithdraw'));
      await waitFor(tester, withdraw, 'the consent card\'s "Withdraw" button');
      await tester.ensureVisible(withdraw);
      await tester.pumpAndSettle();
      await tester.tap(withdraw);
      await waitFor(tester, find.byKey(const ValueKey('aiConsent-none')),
          'the consent card "not given" after withdrawing');
      expect(shown(l10n.aiConsentNotGiven), findsOneWidget);
      expect(await consent.hasCurrentConsent(), isFalse);
      expect(await keys.read(), 'sk-or-v1-integration');

      final disconnect = find.byKey(const ValueKey('aiDisconnect'));
      await tester.ensureVisible(disconnect);
      await tester.pumpAndSettle();
      await tester.tap(disconnect);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('aiDisconnectConfirm')));
      // The state changes once the device's secure storage has deleted the key, which may be
      // after the dialog has closed (nightly iOS tablet run 50596372635).
      await waitFor(tester, shown(l10n.aiNotConnected),
          '"not connected" after disconnecting');
      expect(shown(l10n.aiNotConnected), findsOneWidget);
      expect(await keys.read(), isNull);
      // Only the key check and the model list were asked; nothing else left the app.
      expect(requests.toSet(), {'GET /api/v1/key', 'GET /api/v1/models'});
    });

    testWidgets(
        'the cost gate: switched on with a tiny limit, a paid send asks a '
        'parent in ${locale.languageCode}', (tester) async {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final l10n = lookupAppLocalizations(locale);
      final language = locale.languageCode;
      final keys = SecureKeyStore();
      final consent = ConsentStore(provider: openRouterOwnId);
      final costs = CostGatePrefs();
      await keys.write('sk-or-v1-integration');
      await consent.give();
      await costs.saveGate(const CostGate());
      addTearDown(keys.delete);
      addTearDown(consent.withdraw);
      addTearDown(() => costs.saveGate(const CostGate()));
      requests.clear();

      await binding.convertFlutterSurfaceToImage();
      final client = OpenAiCompatibleProvider(http: openRouter);
      await pumpKritzelApp(tester,
          overrides: [aiProviderProvider.overrideWithValue(client)]);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();
      await passParentGate(tester);
      await tester.pumpAndSettle();
      // below the fold of a tablet held sideways: the hub scrolls
      await tester.ensureVisible(find.byKey(const ValueKey('settingsAi')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settingsAi')));
      await tester.pumpAndSettle();

      // Off by default; switched on, the daily limit shows (0.50 USD).
      final toggle = find.byKey(const ValueKey('aiCostGateSwitch'));
      await waitFor(tester, toggle, 'the cost gate switch');
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      await tester.tap(toggle);
      final limit = find.byKey(const ValueKey('aiCostGateLimit'));
      await waitFor(tester, limit, 'the daily limit field');
      // Under one cent is refused (plan exploration-fixes, U19).
      await typeInto(tester, limit, language == 'de' ? '0,001' : '0.001');
      await tester.pumpAndSettle();
      expect(shown(l10n.aiCostGateLimitTooSmall), findsOneWidget);
      expect((await costs.gate()).dailyLimitUsd, CostGate.defaultLimitUsd);
      // Open the screen again: a second typing into the same field gets the old text back
      // from Android's keyboard (`support/typing.dart`).
      await goBack(tester);
      await tester.pumpAndSettle();
      // below the fold of a tablet held sideways: the hub scrolls
      await tester.ensureVisible(find.byKey(const ValueKey('settingsAi')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settingsAi')));
      await tester.pumpAndSettle();
      await waitFor(tester, limit, 'the daily limit field again');
      final tiny = language == 'de' ? '0,01' : '0.01';
      await typeInto(tester, limit, tiny);
      for (var i = 0;
          i < 100 && (await costs.gate()).dailyLimitUsd != 0.01;
          i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(await costs.gate(),
          const CostGate(enabled: true, dailyLimitUsd: 0.01));
      await tester.ensureVisible(limit);
      await tester.pumpAndSettle();
      await binding.takeScreenshot('ai-cost-gate-$language');

      // A paid send (the bundled default model) that would cost 2 cents: the parent gate.
      final result = <bool>[];
      // A new scope (its own key): the app's scope above has more overrides, which a scope
      // can't drop when it is updated.
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [aiProviderProvider.overrideWithValue(client)],
        child: lookHarnessApp(
          locale: locale,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  key: const ValueKey('send'),
                  onPressed: () async => result.add(await ensureAiSend(context,
                      slot: AiModelSlot.vision, maxCostUsd: () async => 0.02)),
                  child: const Text('Send'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await waitFor(tester, find.byKey(const ValueKey('parentGate')),
          'the parent gate before a paid send over the limit');
      expect(shown(l10n.aiCostGateAction(tiny)), findsOneWidget);
      await binding.takeScreenshot('ai-cost-gate-send-$language');
      await tester.tap(find.byKey(const ValueKey('parentGateCancel')));
      await tester.pumpAndSettle();
      expect(result, [false]);
      // Nothing was sent.
      expect(requests.where((r) => r.startsWith('POST')), isEmpty);
    });

    testWidgets(
        'the send notice shows what goes out and its cost in '
        '${locale.languageCode}', (tester) async {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final l10n = lookupAppLocalizations(locale);
      final language = locale.languageCode;
      final keys = SecureKeyStore();
      final consent = ConsentStore(provider: openRouterOwnId);
      await keys.write('sk-or-v1-integration');
      await consent.give();
      addTearDown(keys.delete);
      addTearDown(consent.withdraw);
      requests.clear();

      await binding.convertFlutterSurfaceToImage();
      // A harness screen: no consumer shows the notice yet (batch "AI scan").
      await tester.pumpWidget(ProviderScope(
        overrides: [
          aiProviderProvider
              .overrideWithValue(OpenAiCompatibleProvider(http: openRouter)),
        ],
        child: lookHarnessApp(
          locale: locale,
          home: Scaffold(
            appBar: AppBar(title: const Text('AiSendNotice')),
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                AiSendNotice(_scanLikeRequest()),
                const SizedBox(height: 24),
                FilledButton(onPressed: () {}, child: const Text('Send')),
              ]),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      String notice() => tester
          .widget<Text>(find.byKey(const ValueKey('aiSendNoticeText')))
          .data!;
      // The estimate fetches the model list (a real async call): wait for the cost.
      // The fake prices make it cost less than a cent.
      for (var i = 0;
          i < 100 && !notice().contains(l10n.aiSendNoticeCostUnderCent);
          i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(notice(), startsWith(l10n.aiSendNoticePictures(1)));
      expect(notice(), endsWith(l10n.aiSendNoticeCostUnderCent));
      expect(notice(), isNot(contains(l10n.aiSendNoticeCostUnknown)));
      // Let the frame with the cost reach the screen before the screenshot.
      await tester.pumpAndSettle();
      await binding.takeScreenshot('ai-send-notice-$language');
      // Only the public model list for the estimate; nothing was sent.
      expect(requests.toSet(), {'GET /api/v1/models'});
    });
  }
}

/// A request like the scan's: instructions, a little text and one small picture.
AiRequest _scanLikeRequest() => AiRequest(
      slot: AiModelSlot.vision,
      instructions: 'Name the figures in the boxes.',
      parts: [
        const AiText('Boxes 1 to 3.'),
        AiImage(Uint8List(200 * 1024), 'image/jpeg'),
      ],
      schemaName: 'figures',
      jsonSchema: PortableSchema.object(const {}),
      maxOutputTokens: 1000,
    );

const _keyJson = '{"data": {"label": "Kritzel-Theater", "limit": 5, '
    '"limit_remaining": 4.25, "usage": 0.75, "is_free_tier": false}}';

const _modelsJson = '{"data": ['
    '{"id": "meta/muse-ember-1.1:free", "name": "Meta: Muse Ember 1.1 (free)", '
    '"architecture": {"input_modalities": ["text", "image"], "output_modalities": ["text"]}, '
    '"pricing": {"prompt": "0", "completion": "0"}, '
    '"supported_parameters": ["max_tokens", "reasoning", "response_format", "structured_outputs"]}, '
    '{"id": "meta/muse-ember-1.1", "name": "Meta: Muse Ember 1.1", '
    '"architecture": {"input_modalities": ["text", "image"], "output_modalities": ["text"]}, '
    '"pricing": {"prompt": "0.00000007", "completion": "0.00000035"}, '
    '"supported_parameters": ["max_tokens", "reasoning", "response_format", "structured_outputs"]}, '
    '{"id": "anthropic/claude-haiku-5.5", "name": "Anthropic: Claude Haiku 5.5", '
    '"architecture": {"input_modalities": ["text", "image"], "output_modalities": ["text"]}, '
    '"pricing": {"prompt": "0.000001", "completion": "0.000005"}, '
    '"supported_parameters": ["max_tokens", "reasoning", "response_format", "structured_outputs"]}, '
    '{"id": "google/gemini-3.8-flash", "name": "Google: Gemini 3.8 Flash", '
    '"architecture": {"input_modalities": ["text", "image"], "output_modalities": ["text"]}, '
    '"pricing": {"prompt": "0.000000825", "completion": "0.000004125"}, '
    '"supported_parameters": ["max_tokens", "reasoning", "response_format", "structured_outputs"]}, '
    '{"id": "google/gemma-4-31b-it:free", "name": "Google: Gemma 4 31B (free)", '
    '"architecture": {"input_modalities": ["text", "image"], "output_modalities": ["text"]}, '
    '"pricing": {"prompt": "0", "completion": "0"}, "context_length": 131072, '
    '"supported_parameters": ["max_tokens", "response_format"]}, '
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
