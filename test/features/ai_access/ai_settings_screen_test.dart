// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/rendering.dart' show RenderParagraph;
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
import 'package:kritzel_theater/features/ai_access/settings/presentation/model_slot_tile.dart'
    show aiModelsProvider;
import 'package:kritzel_theater/features/ai_access/settings/presentation/settings_common.dart'
    show formatUsd;
import 'package:kritzel_theater/features/ai_access/settings/presentation/ai_settings_screen.dart'
    show settingsSlots;
import 'package:kritzel_theater/features/ai_access/settings/presentation/audience_card.dart'
    show audienceTexts;
import 'package:kritzel_theater/features/ai_access/settings/presentation/free_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../support/finding.dart';
import '../../support/look_app.dart';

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
      bool allowsFreeModels = true,
      String defaults = '{"vision": "google/gemini-3.1-flash-lite", '
          '"story": "google/gemini-3.1-flash-lite", '
          '"writer": "google/gemini-3.1-flash-lite", "recommended": {"vision": '
          '["qwen/qwen3-vl-8b-instruct", "amazon/ergo-1.0"]}}'}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(prefs);
    calls = [];
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        ...lookOverrides(),
        aiConnectionProvider.overrideWith(() => _FakeConnection(state, calls,
            failure: failure, connectsAtOnce: connectsAtOnce)),
        aiModelsProvider.overrideWith(
            (ref) async => offline ? throw const AiOffline() : models),
        consentStoreProvider
            .overrideWithValue(ConsentStore(provider: 'openrouter-own')),
        modelSettingsProvider
            .overrideWithValue(ModelSettings(defaults: () async => defaults)),
        aiAllowsFreeModelsProvider
            .overrideWith((ref) async => allowsFreeModels),
      ],
      child: withLook(MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AiSettingsScreen(),
      )),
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
        expect(saying(l10n.aiNotConnected), findsOneWidget);
        for (final key in ['aiConnect', 'aiPasteKey']) {
          final button = find.byKey(ValueKey(key));
          expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        }
        expect(find.byKey(const ValueKey('aiSlot-vision')), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('waiting for OpenRouter: cancel ($name)', (tester) async {
        await pump(tester, const AiWaitingForLogin(),
            size: size, locale: locale);
        expect(saying(l10n.aiWaiting), findsOneWidget);
        final cancel = find.byKey(const ValueKey('aiCancelLogin'));
        await tester.ensureVisible(cancel);
        await tester.pump();
        expect(tester.getSize(cancel).height, greaterThanOrEqualTo(48));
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
        expect(saying(l10n.aiConnected), findsOneWidget);
        expect(saying(l10n.aiKeyLabel('Kritzel-Theater')), findsOneWidget);
        expect(saying(l10n.aiLimit(formatUsd(5, language))), findsOneWidget);
        expect(saying(l10n.aiUsed(formatUsd(0.75, language))), findsOneWidget);
        Finder inSlot(String slot, Finder finder) => find.descendant(
            of: find.byKey(ValueKey('aiSlot-$slot')), matching: finder);
        await tester.ensureVisible(find.byKey(const ValueKey('aiSlot-vision')));
        expect(inSlot('vision', saying('Google: Gemini 3.1 Flash Lite')),
            findsOneWidget);
        expect(inSlot('vision', saying(l10n.aiModelDefault)), findsOneWidget);
        final price = estimateCost(typicalVisionRequest, _models.first).maxUsd;
        expect(
            inSlot('vision',
                saying(l10n.aiPricePerPicture(formatUsd(price, language)))),
            findsOneWidget);
        // The story slot (plan script-author): its model and the price per story.
        await tester.ensureVisible(find.byKey(const ValueKey('aiSlot-story')));
        expect(inSlot('story', saying(l10n.aiSlotStory)), findsOneWidget);
        expect(inSlot('story', saying('Google: Gemini 3.1 Flash Lite')),
            findsOneWidget);
        final perStory =
            estimateCost(typicalStoryRequest, _models.first).maxUsd;
        expect(
            inSlot('story',
                saying(l10n.aiPricePerStory(formatUsd(perStory, language)))),
            findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('key no longer valid: reconnect ($name)', (tester) async {
        await pump(tester, const AiKeyRejected(), size: size, locale: locale);
        expect(saying(l10n.aiKeyRejected), findsOneWidget);
        expect(actionSaying(l10n.aiReconnect), findsOneWidget);
        final connect = find.byKey(const ValueKey('aiConnect'));
        await tester.ensureVisible(connect);
        await tester.pump();
        await tester.tap(connect);
        await settle(tester);
        expect(calls, ['login']);
        expect(saying(l10n.aiWaiting), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('connected but unchecked (offline)', (tester) async {
    await pump(tester, const AiConnected(null), offline: true);
    expect(saying('The key couldn\'t be checked right now.'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('aiSlot-vision')));
    Finder inVision(Finder finder) => find.descendant(
        of: find.byKey(const ValueKey('aiSlot-vision')), matching: finder);
    // The stored choice stays, shown by its id, with the offline note.
    expect(inVision(saying('google/gemini-3.1-flash-lite')), findsOneWidget);
    expect(
        inVision(saying(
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
    expect(saying('Connected'), findsOneWidget);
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

    // With the current consent stored, connecting again asks nothing (stored for OpenRouter's
    // base URL before plan provider-port: it counts for `openrouter-own`).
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
    await tester.tap(actionSaying('Cancel'));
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
    expect(saying('OpenRouter doesn\'t accept this key.'), findsOneWidget);
    expect(saying('Not connected'), findsOneWidget);
  });

  testWidgets('a failed login shows why', (tester) async {
    await pump(tester, const AiDisconnected(),
        failure: const LoginFailure(LoginError.timedOut));
    await tester.tap(find.byKey(const ValueKey('aiConnect')));
    await tester.pumpAndSettle();
    expect(saying('No answer from OpenRouter in time. Try again.'),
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
    expect(saying('Not connected'), findsOneWidget);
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
      // Only the listed models that take images and answer in a schema, recommended first.
      expect(
          find.byKey(const ValueKey('aiModel-amazon/ergo-1.0')), findsNothing);
      final qwen =
          find.byKey(const ValueKey('aiModel-qwen/qwen3-vl-8b-instruct'));
      final gemini =
          find.byKey(const ValueKey('aiModel-google/gemini-3.1-flash-lite'));
      expect(
          tester.getTopLeft(qwen).dy, lessThan(tester.getTopLeft(gemini).dy));
      expect(tester.getSize(qwen).height, greaterThanOrEqualTo(72));
      expect(find.descendant(of: gemini, matching: saying('Default')),
          findsOneWidget);

      await tester.enterText(
          find.byKey(const ValueKey('aiModelSearch')), 'zzz');
      await tester.pumpAndSettle();
      expect(saying('No model matches.'), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('aiModelSearch')), 'qwen');
      await tester.pumpAndSettle();
      expect(gemini, findsNothing);
      await tester.tap(qwen);
      await tester.pumpAndSettle();

      expect(saying('Qwen: Qwen3 VL 8B Instruct'), findsOneWidget);
      expect(
          (await SharedPreferences.getInstance())
              .getString('ai_access.model.vision'),
          'qwen/qwen3-vl-8b-instruct');
      expect(tester.takeException(), isNull);
    });
  }

  // The bundled recommendation (owner, 2026-12-16): the free Muse Ember 1.1, the paid Muse Ember
  // (default), Claude Haiku 5.5; a paid model not in models.json stays hidden (plan
  // provider-port).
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
      '"writer": "meta/muse-ember-1.1", '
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
          'models in order, the free one as free, no unlisted paid one '
          '($label, ${locale.languageCode})', (tester) async {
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
        expect(inVision(saying('Meta: Muse Ember 1.1')), findsOneWidget);
        expect(
            inVision(saying(priceOf('meta/muse-ember-1.1'))), findsOneWidget);

        final choose = find.byKey(const ValueKey('aiChooseModel-vision'));
        await tester.ensureVisible(choose);
        await tester.tap(choose);
        await tester.pumpAndSettle();
        final order = [
          'meta/muse-ember-1.1:free',
          'meta/muse-ember-1.1',
          'anthropic/claude-haiku-5.5',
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
              expect(
                  inTile(id, saying(l10n.aiModelRecommended)), findsOneWidget);
              expect(inTile(id, find.textContaining(l10n.aiPriceFree)),
                  findsOneWidget);
            case 'meta/muse-ember-1.1':
              expect(inTile(id, saying(l10n.aiModelDefault)), findsOneWidget);
              expect(
                  inTile(id, find.textContaining(priceOf(id))), findsOneWidget);
            case 'anthropic/claude-haiku-5.5':
              expect(
                  inTile(id, saying(l10n.aiModelRecommended)), findsOneWidget);
              expect(
                  inTile(id, find.textContaining(priceOf(id))), findsOneWidget);
          }
        }
        expect(places, [...places]..sort(),
            reason: 'recommended first, in order');
        expect(tile('cheap/vision'), findsNothing,
            reason: 'a paid model not in models.json stays hidden');
        expect(tester.takeException(), isNull);
      });
    }
  }

  // The story's two steps (plan writer-slot): "Writes the story" (the slot writer, which takes a
  // model without structured outputs) above "Sets the stage" (the slot story).
  const textWriter = AiModelInfo(
    id: 'text/writer',
    name: 'Text Writer',
    takesImages: false,
    structuredOutputs: false,
    promptUsdPerToken: 0.0000008,
    completionUsdPerToken: 0.000004,
  );
  const writerDefaults = '{"vision": "google/gemini-3.1-flash-lite", '
      '"story": "google/gemini-3.1-flash-lite", "writer": "text/writer", '
      '"recommended": {"writer": ["text/writer", '
      '"google/gemini-3.1-flash-lite"]}}';
  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(820, 1180), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      final l10n = lookupAppLocalizations(locale);
      testWidgets(
          'two rows for a story, the writer above the stager, each with its '
          'own picker ($label, ${locale.languageCode})', (tester) async {
        await pump(tester, const AiConnected(_info),
            size: size,
            locale: locale,
            models: [..._models, textWriter],
            defaults: writerDefaults);
        final language = locale.toLanguageTag();
        Finder row(String slot) => find.byKey(ValueKey('aiSlot-$slot'));
        Finder inRow(String slot, Finder finder) =>
            find.descendant(of: row(slot), matching: finder);

        await tester.ensureVisible(row('writer'));
        await tester.pumpAndSettle();
        expect(inRow('writer', saying(l10n.aiSlotWriter)), findsOneWidget);
        expect(inRow('writer', saying(l10n.aiSlotWriterHint)), findsOneWidget);
        expect(inRow('writer', saying('Text Writer')), findsOneWidget);
        expect(inRow('writer', saying(l10n.aiModelDefault)), findsOneWidget);
        final perStory = formatUsd(
            estimateCost(typicalWriterRequest, textWriter).maxUsd, language);
        expect(inRow('writer', saying(l10n.aiPricePerStory(perStory))),
            findsOneWidget);
        await tester.ensureVisible(row('story'));
        await tester.pumpAndSettle();
        expect(inRow('story', saying(l10n.aiSlotStory)), findsOneWidget);
        expect(inRow('story', saying(l10n.aiSlotStoryHint)), findsOneWidget);
        // In the order they run: pictures, the writing, the staging.
        double top(String slot) => tester.getTopLeft(row(slot)).dy;
        expect(top('vision'), lessThan(top('writer')));
        expect(top('writer'), lessThan(top('story')));

        // The writer's picker lists the text-only model; choosing another is stored for the
        // writer alone.
        final chooseWriter = find.byKey(const ValueKey('aiChooseModel-writer'));
        await tester.ensureVisible(chooseWriter);
        await tester.pumpAndSettle();
        expect(tester.getSize(chooseWriter).height, greaterThanOrEqualTo(48));
        await tester.tap(chooseWriter);
        await tester.pumpAndSettle();
        expect(
            find.byKey(const ValueKey('aiModel-text/writer')), findsOneWidget);
        await tester.tap(
            find.byKey(const ValueKey('aiModel-google/gemini-3.1-flash-lite')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(row('writer'));
        await tester.pumpAndSettle();
        expect(inRow('writer', saying('Google: Gemini 3.1 Flash Lite')),
            findsOneWidget);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('ai_access.model.writer'),
            'google/gemini-3.1-flash-lite');
        expect(prefs.getString('ai_access.model.story'), isNull);

        // The stager's picker doesn't offer a model without structured outputs.
        final chooseStory = find.byKey(const ValueKey('aiChooseModel-story'));
        await tester.ensureVisible(chooseStory);
        await tester.pumpAndSettle();
        await tester.tap(chooseStory);
        await tester.pumpAndSettle();
        expect(
            find.byKey(const ValueKey('aiModel-google/gemini-3.1-flash-lite')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('aiModel-text/writer')), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  test('the settings show every slot once', () {
    expect(settingsSlots.toSet(), AiModelSlot.values.toSet());
    expect(settingsSlots, hasLength(AiModelSlot.values.length));
  });

  testWidgets(
      'an earlier story choice shows as the writer until the writer has its '
      'own', (tester) async {
    await pump(tester, const AiConnected(_info),
        models: [..._models, textWriter],
        defaults: writerDefaults,
        prefs: const {'ai_access.model.story': 'qwen/qwen3-vl-8b-instruct'});
    final l10n = lookupAppLocalizations(const Locale('en'));
    final writer = find.byKey(const ValueKey('aiSlot-writer'));
    await tester.ensureVisible(writer);
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: writer, matching: saying('Qwen: Qwen3 VL 8B Instruct')),
        findsOneWidget);
    expect(find.descendant(of: writer, matching: saying(l10n.aiModelDefault)),
        findsNothing);
  });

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
      expect(find.descendant(of: paid, matching: saying('Default')),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  // The switch "Show unmeasured free models" (plan provider-port): off, the picker lists only
  // models.json; on, OpenRouter's other free models that meet the slot's requirements follow
  // under a warning.
  const unmeasuredModels = [
    ...recommendedModels,
    AiModelInfo(
      id: 'google/gemma-4-31b-it:free',
      name: 'Google: Gemma 4 31B (free)',
      takesImages: true,
      structuredOutputs: false,
      jsonMode: true,
      contextTokens: 128000,
      promptUsdPerToken: 0,
      completionUsdPerToken: 0,
    ),
    AiModelInfo(
      id: 'z-ai/glm-5.3:free',
      name: 'Z.ai: GLM 5.3 (free)',
      takesImages: false,
      structuredOutputs: false,
      jsonMode: true,
      promptUsdPerToken: 0,
      completionUsdPerToken: 0,
    ),
    AiModelInfo(
      id: 'tiny/vision:free',
      name: 'Tiny context (free)',
      takesImages: true,
      structuredOutputs: true,
      contextTokens: 8000,
      promptUsdPerToken: 0,
      completionUsdPerToken: 0,
    ),
  ];
  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(820, 1180), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      final l10n = lookupAppLocalizations(locale);
      final name = '$label, ${locale.languageCode}';
      Finder tile(String id) => find.byKey(ValueKey('aiModel-$id'));

      Future<void> openPicker(WidgetTester tester, AiModelSlot slot) async {
        final choose = find.byKey(ValueKey('aiChooseModel-${slot.name}'));
        await tester.ensureVisible(choose);
        await tester.tap(choose);
        await tester.pumpAndSettle();
      }

      testWidgets('switch off: the picker lists only models.json ($name)',
          (tester) async {
        await pump(tester, const AiConnected(_info),
            size: size,
            locale: locale,
            models: unmeasuredModels,
            defaults: recommendedDefaults);
        final toggle = find.byKey(const ValueKey('aiShowUnmeasuredFree'));
        await tester.ensureVisible(toggle);
        expect(saying(l10n.aiShowUnmeasuredFree), findsOneWidget);
        expect(saying(l10n.aiShowUnmeasuredFreeHint), findsOneWidget);
        expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
        await openPicker(tester, AiModelSlot.vision);
        expect(tile('meta/muse-ember-1.1'), findsOneWidget);
        for (final id in [
          'google/gemma-4-31b-it:free',
          'z-ai/glm-5.3:free',
          'tiny/vision:free',
          'cheap/vision',
        ]) {
          expect(tile(id), findsNothing, reason: id);
        }
        expect(find.byKey(const ValueKey('aiUnmeasuredWarning')), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
          'switch on: the free models that meet the slot follow under the '
          'warning ($name)', (tester) async {
        await pump(tester, const AiConnected(_info),
            size: size,
            locale: locale,
            models: unmeasuredModels,
            defaults: recommendedDefaults);
        final toggle = find.byKey(const ValueKey('aiShowUnmeasuredFree'));
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
        expect(
            (await SharedPreferences.getInstance())
                .getBool('ai_access.showUnmeasuredFree'),
            isTrue);

        await openPicker(tester, AiModelSlot.vision);
        final scrollable = find.descendant(
            of: find.byKey(const ValueKey('aiModelList')),
            matching: find.byType(Scrollable));
        final warning = find.byKey(const ValueKey('aiUnmeasuredWarning'));
        await tester.scrollUntilVisible(warning, 80, scrollable: scrollable);
        expect(saying(l10n.aiUnmeasuredWarning), findsOneWidget);
        final gemma = tile('google/gemma-4-31b-it:free');
        await tester.scrollUntilVisible(gemma, 80, scrollable: scrollable);
        await tester.pumpAndSettle();
        expect(
            find.descendant(
                of: gemma, matching: saying(l10n.aiModelUnmeasured)),
            findsOneWidget);
        expect(tester.getTopLeft(gemma).dy,
            greaterThan(tester.getTopLeft(warning).dy));
        // A text-only model doesn't fit the scan, one with too little context neither; a paid
        // one not in models.json stays hidden.
        for (final id in [
          'z-ai/glm-5.3:free',
          'tiny/vision:free',
          'cheap/vision'
        ]) {
          expect(tile(id), findsNothing, reason: id);
        }
        await tester.tap(gemma);
        await tester.pumpAndSettle();
        expect(
            (await SharedPreferences.getInstance())
                .getString('ai_access.model.vision'),
            'google/gemma-4-31b-it:free');

        // The story slot takes the text-only free model.
        await openPicker(tester, AiModelSlot.story);
        final story = find.descendant(
            of: find.byKey(const ValueKey('aiModelList')),
            matching: find.byType(Scrollable));
        await tester.scrollUntilVisible(tile('z-ai/glm-5.3:free'), 80,
            scrollable: story);
        expect(tile('z-ai/glm-5.3:free'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
      'a provider without free models: no switch and no free model listed',
      (tester) async {
    await pump(tester, const AiConnected(_info),
        models: unmeasuredModels,
        defaults: recommendedDefaults,
        allowsFreeModels: false,
        prefs: const {'ai_access.showUnmeasuredFree': true});
    expect(find.byKey(const ValueKey('aiShowUnmeasuredFree')), findsNothing);
    final choose = find.byKey(const ValueKey('aiChooseModel-vision'));
    await tester.ensureVisible(choose);
    await tester.tap(choose);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('aiModel-meta/muse-ember-1.1')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('aiModel-meta/muse-ember-1.1:free')),
        findsNothing);
    expect(find.byKey(const ValueKey('aiModel-google/gemma-4-31b-it:free')),
        findsNothing);
    expect(find.byKey(const ValueKey('aiUnmeasuredWarning')), findsNothing);
  });

  testWidgets('the model picker offline keeps the choice and says so',
      (tester) async {
    await pump(tester, const AiConnected(_info), offline: true);
    final choose = find.byKey(const ValueKey('aiChooseModel-vision'));
    await tester.ensureVisible(choose);
    await tester.tap(choose);
    await tester.pumpAndSettle();
    // the list's answer arrives after the still waiting mark was drawn
    // the still waiting mark leaves nothing to settle: the answer comes after the
    // provider's own tries
    for (var i = 0;
        i < 90 &&
            find.byKey(const ValueKey('aiModelsOffline')).evaluate().isEmpty;
        i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.byKey(const ValueKey('aiModelsOffline')), findsOneWidget);
  });

  test('amounts in USD get more digits when small', () {
    expect(formatUsd(5, 'en'), 'USD5.00');
    expect(formatUsd(0.0019, 'en'), 'USD0.0019');
    expect(formatUsd(0, 'en'), 'USD0.00');
    expect(formatUsd(0.75, 'de'), '0,75\u00a0USD');
  });

  // "Who are the stories for?" (plan audience-setting; plan story-audiences): four choices with
  // the looks' names, kids by default, a choice and the extra rules stored at once, at phone and
  // tablet sizes in both languages.
  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(820, 1180), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      final l10n = lookupAppLocalizations(locale);
      final name = '$label, ${locale.languageCode}';

      testWidgets(
          'the audience: four choices, kids by default, a choice stored ($name)',
          (tester) async {
        await pump(tester, const AiDisconnected(), size: size, locale: locale);
        final card = find.byKey(const ValueKey('aiAudience'));
        await tester.ensureVisible(card);
        expect(saying(l10n.aiAudienceHeading), findsOneWidget);
        expect([
          for (final tile in tester.widgetList<RadioListTile<String>>(
              find.byType(RadioListTile<String>)))
            tile.value
        ], [
          'little',
          'child',
          'teen',
          'adult'
        ]);
        for (final (key, title, hint) in [
          ('little', l10n.audienceLittle, l10n.audienceLittleHint),
          ('child', l10n.audienceChild, l10n.audienceChildHint),
          ('teen', l10n.audienceTeen, l10n.audienceTeenHint),
          ('adult', l10n.audienceAdult, l10n.audienceAdultHint),
        ]) {
          final tile = find.byKey(ValueKey('aiAudience-$key'));
          expect(find.descendant(of: tile, matching: saying(title)),
              findsOneWidget);
          expect(find.descendant(of: tile, matching: saying(hint)),
              findsOneWidget);
          expect(tester.getSize(tile).height, greaterThanOrEqualTo(72));
        }
        RadioListTile<String> radio(String id) =>
            tester.widget<RadioListTile<String>>(
                find.byKey(ValueKey('aiAudience-$id')));
        String? selected() => tester
            .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .groupValue;
        expect(radio('child').value, 'child');
        expect(selected(), 'child');

        for (final id in ['teen', 'little']) {
          final tile = find.byKey(ValueKey('aiAudience-$id'));
          await tester.ensureVisible(tile);
          await tester.tap(tile);
          await tester.pumpAndSettle();
          expect(selected(), id);
          expect(
              (await SharedPreferences.getInstance())
                  .getString('ai_access.audience'),
              id);
        }

        final extra = find.byKey(const ValueKey('aiExtraRules'));
        await tester.ensureVisible(extra);
        await tester.enterText(extra, 'No spiders, please.');
        await tester.pumpAndSettle();
        expect(
            (await SharedPreferences.getInstance())
                .getString('ai_access.audience.extraRules'),
            'No spiders, please.');
        expect(saying(l10n.aiExtraRulesHint), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  // The names are the looks' (plan story-audiences, "The texts").
  test('the four choices carry the looks\' names', () {
    final en = lookupAppLocalizations(const Locale('en'));
    final de = lookupAppLocalizations(const Locale('de'));
    expect([
      for (final a in AiAudience.known) audienceTexts(en, a).$1
    ], [
      'For the little ones',
      'For kids',
      'For big kids and teens',
      'For grown-ups'
    ]);
    expect([for (final a in AiAudience.known) audienceTexts(de, a).$1],
        ['Für die Kleinsten', 'Für Kinder', 'Für Große', 'Für Erwachsene']);
    // An unknown id reads as the default's.
    expect(audienceTexts(en, const AiAudience('someone-new')).$1, 'For kids');
  });

  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(820, 1180), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      testWidgets(
          'the four choices fit at text scale 2.0 ($label, '
          '${locale.languageCode})', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pump(tester, const AiDisconnected(), size: size, locale: locale);
        final l10n = lookupAppLocalizations(locale);
        final card = tester.getRect(find.byKey(const ValueKey('aiAudience')));
        for (final audience in AiAudience.known) {
          final tile = find.byKey(ValueKey('aiAudience-${audience.id}'));
          await tester.ensureVisible(tile);
          await tester.pump();
          final (title, hint) = audienceTexts(l10n, audience);
          for (final text in [title, hint]) {
            final shown = find.descendant(of: tile, matching: saying(text));
            expect(shown, findsOneWidget);
            // Whole inside its tile: nothing cut off or drawn over its neighbour.
            final box = tester.getRect(shown);
            final within = tester.getRect(tile);
            expect(box.left >= within.left && box.right <= within.right, isTrue,
                reason: '${audience.id}: $text');
            expect(box.top >= within.top && box.bottom <= within.bottom, isTrue,
                reason: '${audience.id}: $text');
            final paragraph = tester.renderObject<RenderParagraph>(find
                .descendant(of: shown, matching: find.byType(RichText))
                .first);
            expect(paragraph.didExceedMaxLines, isFalse,
                reason: '${audience.id}: $text');
          }
          expect(tester.getSize(tile).width, lessThanOrEqualTo(card.width));
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
      'the stored audience and extra rules show; child removes the entry',
      (tester) async {
    await pump(tester, const AiDisconnected(), prefs: const {
      'ai_access.audience': 'adult',
      'ai_access.audience.extraRules': 'Only rhymes.',
    });
    expect(
        tester
            .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .groupValue,
        'adult');
    expect(saying('Only rhymes.'), findsOneWidget);
    final child = find.byKey(const ValueKey('aiAudience-child'));
    await tester.ensureVisible(child);
    await tester.tap(child);
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('ai_access.audience'), isNull);
    expect(prefs.getString('ai_access.audience.extraRules'), 'Only rhymes.');
    await tester.enterText(find.byKey(const ValueKey('aiExtraRules')), '  ');
    await tester.pumpAndSettle();
    expect(prefs.getString('ai_access.audience.extraRules'), isNull);
  });

  testWidgets('an unknown stored audience reads as young children',
      (tester) async {
    await pump(tester, const AiDisconnected(),
        prefs: const {'ai_access.audience': 'grown-ups-plus'});
    expect(
        tester
            .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .groupValue,
        'child');
  });
}
