// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/consent_store.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/model_settings.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_connection.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/presentation/ai_providers.dart';
import 'package:kritzel_theater/features/ai_access/settings/presentation/ai_settings_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _info = KeyInfo(
    label: 'Kritzel-Theater', limitUsd: 5, usageUsd: 0.75, remainingUsd: 4.25);

/// A connection whose actions only record what was asked.
class _FakeConnection extends AiConnectionNotifier {
  _FakeConnection(this.initial, this.calls,
      {this.failure, this.connectsAtOnce = false});

  final AiConnectionState initial;
  final List<String> calls;
  final Object? failure;

  /// Whether a login connects at once (instead of staying in the waiting state).
  final bool connectsAtOnce;

  @override
  Future<AiConnectionState> build() async => initial;

  @override
  Future<Object?> connectByLogin(String Function(bool success) page) async {
    calls.add('login');
    expect(page(true), contains('<!DOCTYPE html>'));
    if (failure == null) {
      state = AsyncData(connectsAtOnce
          ? const AiConnected(_info)
          : const AiWaitingForLogin());
    }
    return failure;
  }

  @override
  void cancelLogin() => calls.add('cancel');

  @override
  Future<Object?> pasteKey(String key) async {
    calls.add('paste $key');
    if (failure != null) return failure;
    state = const AsyncData(AiConnected(_info));
    return null;
  }

  @override
  Future<void> disconnect() async {
    calls.add('disconnect');
    state = const AsyncData(AiDisconnected());
  }
}

const _models = [
  AiModelInfo(
    id: 'google/gemini-3.1-flash-lite',
    name: 'Google: Gemini 3.1 Flash Lite',
    takesImages: true,
    structuredOutputs: true,
    promptUsdPerToken: 0.00000025,
    completionUsdPerToken: 0.0000015,
    imageUsdPerImage: 0.00000025,
  ),
  AiModelInfo(
    id: 'qwen/qwen3-vl-8b-instruct',
    name: 'Qwen: Qwen3 VL 8B Instruct',
    takesImages: true,
    structuredOutputs: true,
    promptUsdPerToken: 0.00000025,
    completionUsdPerToken: 0.00000075,
  ),
  AiModelInfo(
    id: 'amazon/ergo-1.0',
    name: 'Text only',
    takesImages: false,
    structuredOutputs: true,
    promptUsdPerToken: 0.000001,
    completionUsdPerToken: 0.000003,
  ),
];

/// Settles, or pumps a second of frames while the waiting state's progress bar runs.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  if (find.byType(LinearProgressIndicator).evaluate().isEmpty) {
    await tester.pumpAndSettle();
  } else {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

void main() {
  late List<String> calls;

  Future<void> pump(WidgetTester tester, AiConnectionState state,
      {Size size = const Size(390, 844),
      Locale locale = const Locale('en'),
      Object? failure,
      bool offline = false,
      bool connectsAtOnce = false,
      Map<String, Object> prefs = const {},
      List<AiModelInfo> models = _models,
      String defaults = '{"vision": "google/gemini-3.1-flash-lite", '
          '"story": "google/gemini-3.1-flash-lite"}'}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(prefs);
    calls = [];
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        aiConnectionProvider.overrideWith(() => _FakeConnection(state, calls,
            failure: failure, connectsAtOnce: connectsAtOnce)),
        aiModelsProvider.overrideWith(
            (ref) async => offline ? throw const AiOffline() : models),
        consentStoreProvider.overrideWithValue(
            ConsentStore(provider: 'https://openrouter.ai/api/v1')),
        modelSettingsProvider
            .overrideWithValue(ModelSettings(defaults: () async => defaults)),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AiSettingsScreen(),
      ),
    ));
    await settle(tester);
  }

  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(820, 1180), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      final l10n = lookupAppLocalizations(locale);
      final name = '$label, ${locale.languageCode}';

      testWidgets('not connected: connect and paste a key ($name)',
          (tester) async {
        await pump(tester, const AiDisconnected(), size: size, locale: locale);
        expect(find.text(l10n.aiNotConnected), findsOneWidget);
        for (final key in ['aiConnect', 'aiPasteKey']) {
          final button = find.byKey(ValueKey(key));
          expect(tester.getSize(button).height, greaterThanOrEqualTo(64));
        }
        expect(find.byKey(const ValueKey('aiSlot-vision')), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('waiting for OpenRouter: cancel ($name)', (tester) async {
        await pump(tester, const AiWaitingForLogin(),
            size: size, locale: locale);
        expect(find.text(l10n.aiWaiting), findsOneWidget);
        final cancel = find.byKey(const ValueKey('aiCancelLogin'));
        await tester.ensureVisible(cancel);
        await tester.pump();
        expect(tester.getSize(cancel).height, greaterThanOrEqualTo(64));
        await tester.tap(cancel);
        expect(calls, ['cancel']);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
          'connected: limit, usage, the vision model with its price '
          '($name)', (tester) async {
        await pump(tester, const AiConnected(_info),
            size: size, locale: locale);
        final language = locale.toLanguageTag();
        expect(find.text(l10n.aiConnected), findsOneWidget);
        expect(find.text(l10n.aiKeyLabel('Kritzel-Theater')), findsOneWidget);
        expect(find.text(l10n.aiLimit(formatUsd(5, language))), findsOneWidget);
        expect(
            find.text(l10n.aiUsed(formatUsd(0.75, language))), findsOneWidget);
        Finder inSlot(String slot, Finder finder) => find.descendant(
            of: find.byKey(ValueKey('aiSlot-$slot')), matching: finder);
        await tester.ensureVisible(find.byKey(const ValueKey('aiSlot-vision')));
        expect(inSlot('vision', find.text('Google: Gemini 3.1 Flash Lite')),
            findsOneWidget);
        expect(
            inSlot('vision', find.text(l10n.aiModelDefault)), findsOneWidget);
        final price = estimateCost(typicalVisionRequest, _models.first).maxUsd;
        expect(
            inSlot('vision',
                find.text(l10n.aiPricePerPicture(formatUsd(price, language)))),
            findsOneWidget);
        // The story slot (plan script-author): its model and the price per story.
        await tester.ensureVisible(find.byKey(const ValueKey('aiSlot-story')));
        expect(inSlot('story', find.text(l10n.aiSlotStory)), findsOneWidget);
        expect(inSlot('story', find.text('Google: Gemini 3.1 Flash Lite')),
            findsOneWidget);
        final perStory =
            estimateCost(typicalStoryRequest, _models.first).maxUsd;
        expect(
            inSlot('story',
                find.text(l10n.aiPricePerStory(formatUsd(perStory, language)))),
            findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('key no longer valid: reconnect ($name)', (tester) async {
        await pump(tester, const AiKeyRejected(), size: size, locale: locale);
        expect(find.text(l10n.aiKeyRejected), findsOneWidget);
        expect(find.text(l10n.aiReconnect), findsOneWidget);
        final connect = find.byKey(const ValueKey('aiConnect'));
        await tester.ensureVisible(connect);
        await tester.pump();
        await tester.tap(connect);
        await settle(tester);
        expect(calls, ['login']);
        expect(find.text(l10n.aiWaiting), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('connected but unchecked (offline)', (tester) async {
    await pump(tester, const AiConnected(null), offline: true);
    expect(
        find.text('The key couldn\'t be checked right now.'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('aiSlot-vision')));
    Finder inVision(Finder finder) => find.descendant(
        of: find.byKey(const ValueKey('aiSlot-vision')), matching: finder);
    // The stored choice stays, shown by its id, with the offline note.
    expect(inVision(find.text('google/gemini-3.1-flash-lite')), findsOneWidget);
    expect(
        inVision(find.text(
            'The model list can\'t be loaded right now. The current choice stays.')),
        findsOneWidget);
  });

  testWidgets(
      'pasting a key checks it, shows the connection and asks for the '
      'consent', (tester) async {
    await pump(tester, const AiDisconnected());
    await tester.tap(find.byKey(const ValueKey('aiPasteKey')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('aiPasteKeyField')), 'sk-or-v1-test');
    await tester.tap(find.byKey(const ValueKey('aiPasteKeyConfirm')));
    await tester.pumpAndSettle();
    expect(calls, ['paste sk-or-v1-test']);
    expect(find.text('Connected'), findsOneWidget);
    // Right after connecting: the consent.
    expect(find.byKey(const ValueKey('aiConsentDialog')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('aiConsentAgree')));
    await tester.tap(find.byKey(const ValueKey('aiConsentAgree')));
    await tester.pumpAndSettle();
    final given = find.byKey(const ValueKey('aiConsent-given'));
    await tester.ensureVisible(given);
    expect(given, findsOneWidget);
  });

  testWidgets('after a login the consent is asked too, unless it is current',
      (tester) async {
    await pump(tester, const AiDisconnected(), connectsAtOnce: true);
    await tester.tap(find.byKey(const ValueKey('aiConnect')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('aiConsentDialog')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('aiConsentNotNow')));
    await tester.tap(find.byKey(const ValueKey('aiConsentNotNow')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('aiConsent-none')), findsOneWidget);

    // With the current consent stored, connecting again asks nothing.
    await pump(tester, const AiDisconnected(), connectsAtOnce: true, prefs: {
      'ai_access.consent.version': 1,
      'ai_access.consent.givenAt': '2026-12-15T09:00:00.000Z',
      'ai_access.consent.provider': 'https://openrouter.ai/api/v1',
    });
    await tester.tap(find.byKey(const ValueKey('aiConnect')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('aiConsentDialog')), findsNothing);
  });

  testWidgets('a cancelled paste asks no consent', (tester) async {
    await pump(tester, const AiDisconnected());
    await tester.tap(find.byKey(const ValueKey('aiPasteKey')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(find.byKey(const ValueKey('aiConsentDialog')), findsNothing);
  });

  testWidgets('a rejected key shows why', (tester) async {
    await pump(tester, const AiDisconnected(), failure: const AiInvalidKey());
    await tester.tap(find.byKey(const ValueKey('aiPasteKey')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('aiPasteKeyField')), 'sk-bad');
    await tester.tap(find.byKey(const ValueKey('aiPasteKeyConfirm')));
    await tester.pumpAndSettle();
    expect(find.text('OpenRouter doesn\'t accept this key.'), findsOneWidget);
    expect(find.text('Not connected'), findsOneWidget);
  });

  testWidgets('a failed login shows why', (tester) async {
    await pump(tester, const AiDisconnected(),
        failure: const LoginFailure(LoginError.timedOut));
    await tester.tap(find.byKey(const ValueKey('aiConnect')));
    await tester.pumpAndSettle();
    expect(find.text('No answer from OpenRouter in time. Try again.'),
        findsOneWidget);
  });

  testWidgets('disconnect asks first, then deletes the key', (tester) async {
    await pump(tester, const AiConnected(_info));
    final disconnect = find.byKey(const ValueKey('aiDisconnect'));
    await tester.ensureVisible(disconnect);
    await tester.tap(disconnect);
    await tester.pumpAndSettle();
    expect(find.textContaining('openrouter.ai/settings/keys'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('aiDisconnectConfirm')));
    await tester.pumpAndSettle();
    expect(calls, ['disconnect']);
    expect(find.text('Not connected'), findsOneWidget);
  });

  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    testWidgets(
        'the model picker lists vision models, searches and chooses '
        '($label)', (tester) async {
      await pump(tester, const AiConnected(_info), size: size);
      final choose = find.byKey(const ValueKey('aiChooseModel-vision'));
      await tester.ensureVisible(choose);
      await tester.tap(choose);
      await tester.pumpAndSettle();
      // Only models that take images and answer in a schema, cheapest first.
      expect(
          find.byKey(const ValueKey('aiModel-amazon/ergo-1.0')), findsNothing);
      final qwen =
          find.byKey(const ValueKey('aiModel-qwen/qwen3-vl-8b-instruct'));
      final gemini =
          find.byKey(const ValueKey('aiModel-google/gemini-3.1-flash-lite'));
      expect(
          tester.getTopLeft(qwen).dy, lessThan(tester.getTopLeft(gemini).dy));
      expect(tester.getSize(qwen).height, greaterThanOrEqualTo(72));
      expect(find.descendant(of: gemini, matching: find.text('Default')),
          findsOneWidget);

      await tester.enterText(
          find.byKey(const ValueKey('aiModelSearch')), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No model matches.'), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('aiModelSearch')), 'qwen');
      await tester.pumpAndSettle();
      expect(gemini, findsNothing);
      await tester.tap(qwen);
      await tester.pumpAndSettle();

      expect(find.text('Qwen: Qwen3 VL 8B Instruct'), findsOneWidget);
      expect(
          (await SharedPreferences.getInstance())
              .getString('ai_access.model.vision'),
          'qwen/qwen3-vl-8b-instruct');
      expect(tester.takeException(), isNull);
    });
  }

  // The bundled recommendation (owner, 2026-12-16): the free Muse Ember 1.1 (default), the paid
  // Muse Ember, Claude Haiku 5.5; then the others cheapest first.
  const recommendedModels = [
    AiModelInfo(
      id: 'anthropic/claude-haiku-5.5',
      name: 'Anthropic: Claude Haiku 5.5',
      takesImages: true,
      structuredOutputs: true,
      promptUsdPerToken: 0.0000001,
      completionUsdPerToken: 0.0000005,
    ),
    AiModelInfo(
      id: 'meta/muse-ember-1.1',
      name: 'Meta: Muse Ember 1.1',
      takesImages: true,
      structuredOutputs: true,
      promptUsdPerToken: 0.0000001,
      completionUsdPerToken: 0.0000005,
    ),
    AiModelInfo(
      id: 'cheap/vision',
      name: 'Cheap Vision',
      takesImages: true,
      structuredOutputs: true,
      promptUsdPerToken: 0.00000001,
      completionUsdPerToken: 0.00000002,
    ),
    AiModelInfo(
      id: 'meta/muse-ember-1.1:free',
      name: 'Meta: Muse Ember 1.1 (free)',
      takesImages: true,
      structuredOutputs: true,
      promptUsdPerToken: 0,
      completionUsdPerToken: 0,
    ),
  ];
  const recommendedDefaults = '{"vision": "meta/muse-ember-1.1", '
      '"story": "meta/muse-ember-1.1", '
      '"recommended": {"vision": ["meta/muse-ember-1.1:free", '
      '"meta/muse-ember-1.1", "anthropic/claude-haiku-5.5"]}}';
  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(820, 1180), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      final l10n = lookupAppLocalizations(locale);
      testWidgets(
          'the default with its price; the picker lists the recommended '
          'models first, the free one as free ($label, ${locale.languageCode})',
          (tester) async {
        await pump(tester, const AiConnected(_info),
            size: size,
            locale: locale,
            models: recommendedModels,
            defaults: recommendedDefaults);
        final language = locale.toLanguageTag();
        String priceOf(String id) => l10n.aiPricePerPicture(formatUsd(
            estimateCost(typicalVisionRequest,
                recommendedModels.firstWhere((m) => m.id == id)).maxUsd,
            language));
        await tester.ensureVisible(find.byKey(const ValueKey('aiSlot-vision')));
        Finder inVision(Finder finder) => find.descendant(
            of: find.byKey(const ValueKey('aiSlot-vision')), matching: finder);
        expect(inVision(find.text('Meta: Muse Ember 1.1')), findsOneWidget);
        expect(inVision(find.text(priceOf('meta/muse-ember-1.1'))),
            findsOneWidget);

        final choose = find.byKey(const ValueKey('aiChooseModel-vision'));
        await tester.ensureVisible(choose);
        await tester.tap(choose);
        await tester.pumpAndSettle();
        final order = [
          'meta/muse-ember-1.1:free',
          'meta/muse-ember-1.1',
          'anthropic/claude-haiku-5.5',
          'cheap/vision',
        ];
        final scrollable = find.descendant(
            of: find.byKey(const ValueKey('aiModelList')),
            matching: find.byType(Scrollable));
        Finder tile(String id) => find.byKey(ValueKey('aiModel-$id'));
        Finder inTile(String id, Finder finder) =>
            find.descendant(of: tile(id), matching: finder);

        // Each tile's place in the list: its top plus the scroll offset.
        final places = <double>[];
        for (final id in order) {
          await tester.scrollUntilVisible(tile(id), 80, scrollable: scrollable);
          await tester.pumpAndSettle();
          places.add(tester.getTopLeft(tile(id)).dy +
              tester.state<ScrollableState>(scrollable).position.pixels);
          expect(tester.getSize(tile(id)).height, greaterThanOrEqualTo(72));
          switch (id) {
            case 'meta/muse-ember-1.1:free':
              expect(inTile(id, find.text(l10n.aiModelRecommended)),
                  findsOneWidget);
              expect(inTile(id, find.textContaining(l10n.aiPriceFree)),
                  findsOneWidget);
            case 'meta/muse-ember-1.1':
              expect(
                  inTile(id, find.text(l10n.aiModelDefault)), findsOneWidget);
              expect(
                  inTile(id, find.textContaining(priceOf(id))), findsOneWidget);
            case 'anthropic/claude-haiku-5.5':
              expect(inTile(id, find.text(l10n.aiModelRecommended)),
                  findsOneWidget);
              expect(
                  inTile(id, find.textContaining(priceOf(id))), findsOneWidget);
            default:
              expect(inTile(id, find.byType(Chip)), findsNothing);
          }
        }
        expect(places, [...places]..sort(),
            reason: 'recommended first, in order');
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    testWidgets(
        'a recommended model OpenRouter no longer offers is left out '
        '($label)', (tester) async {
      // The free Muse Ember 1.1 was withdrawn on 2026-12-16; the live list lacks it.
      await pump(tester, const AiConnected(_info),
          size: size,
          models: [
            for (final model in recommendedModels)
              if (model.id != 'meta/muse-ember-1.1:free') model,
          ],
          defaults: recommendedDefaults);
      final choose = find.byKey(const ValueKey('aiChooseModel-vision'));
      await tester.ensureVisible(choose);
      await tester.tap(choose);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('aiModel-meta/muse-ember-1.1:free')),
          findsNothing);
      final paid = find.byKey(const ValueKey('aiModel-meta/muse-ember-1.1'));
      final haiku =
          find.byKey(const ValueKey('aiModel-anthropic/claude-haiku-5.5'));
      expect(paid, findsOneWidget);
      expect(tester.getTopLeft(paid).dy, lessThan(tester.getTopLeft(haiku).dy));
      expect(find.descendant(of: paid, matching: find.text('Default')),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the model picker offline keeps the choice and says so',
      (tester) async {
    await pump(tester, const AiConnected(_info), offline: true);
    final choose = find.byKey(const ValueKey('aiChooseModel-vision'));
    await tester.ensureVisible(choose);
    await tester.tap(choose);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('aiModelsOffline')), findsOneWidget);
  });

  test('amounts in USD get more digits when small', () {
    expect(formatUsd(5, 'en'), 'USD5.00');
    expect(formatUsd(0.0019, 'en'), 'USD0.0019');
    expect(formatUsd(0, 'en'), 'USD0.00');
    expect(formatUsd(0.75, 'de'), '0,75\u00a0USD');
  });
}
