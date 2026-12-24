// SPDX-License-Identifier: AGPL-3.0-or-later

// The cost gate for paid requests (owner, 2026-12-17; architecture review A7, plan
// scan-follow-ups T7): the rule, today's spend on the device, the gateway's bookkeeping, the
// setting in the AI settings and the parent gate before a send.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/consent_store.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/cost_gate_prefs.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/model_settings.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/open_router_client.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_connection.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/cost_gate.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/output_check.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/ai_access/gateway/presentation/ai_providers.dart';
import 'package:kritzel_theater/features/ai_access/settings/presentation/ai_settings_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

const _sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

/// A store whose writes fail.
final class _BrokenCosts implements CostGateStore {
  @override
  Future<void> addSpent(double costUsd) async => throw StateError('disk');
  @override
  Future<CostGate> gate() async => const CostGate();
  @override
  Future<void> saveGate(CostGate gate) async {}
  @override
  Future<double> spentToday() async => 0;
}

class _Connected extends AiConnectionNotifier {
  @override
  Future<AiConnectionState> build() async => const AiConnected(
      KeyInfo(label: 'k', limitUsd: 5, usageUsd: 0, remainingUsd: 5));
}

void main() {
  group('the rule', () {
    const on = CostGate(enabled: true, dailyLimitUsd: 0.5);

    test('the limit is at least one cent', () {
      expect(CostGate.minLimitUsd, 0.01);
      expect(CostGate.limitOf(0.001), 0.01);
      expect(CostGate.limitOf(0.01), 0.01);
      expect(CostGate.limitOf(1.25), 1.25);
      for (final broken in [null, 0.0, -3.0, double.nan, double.infinity]) {
        expect(CostGate.limitOf(broken), isNull, reason: '$broken');
      }
      // Not const: the assert runs when the gate is built.
      final tooSmall = [0.005].single;
      expect(() => CostGate(dailyLimitUsd: tooSmall),
          throwsA(isA<AssertionError>()));
    });

    test('off by default: never asks', () {
      const gate = CostGate();
      expect(gate.enabled, isFalse);
      expect(gate.dailyLimitUsd, 0.5);
      expect(
          gate.needsParent(
              model: 'paid/model', spentTodayUsd: 100, estimateUsd: 100),
          isFalse);
    });

    test('on: asks only when today plus the send is over the limit', () {
      expect(
          on.needsParent(
              model: 'paid/model', spentTodayUsd: 0.2, estimateUsd: 0.3),
          isFalse,
          reason: 'exactly at the limit');
      expect(
          on.needsParent(
              model: 'paid/model', spentTodayUsd: 0.2, estimateUsd: 0.31),
          isTrue);
      expect(on.needsParent(model: 'paid/model', spentTodayUsd: 0), isTrue,
          reason: 'an unknown cost asks: nothing paid slips through uncounted');
      expect(
          on.needsParent(model: 'free/model:free', spentTodayUsd: 0), isFalse);
    });

    test('free models never ask', () {
      expect(isFreeModel('meta/muse-ember-1.1:free'), isTrue);
      expect(isFreeModel('meta/muse-ember-1.1'), isFalse);
      expect(
          on.needsParent(
              model: 'meta/muse-ember-1.1:free',
              spentTodayUsd: 9,
              estimateUsd: 9),
          isFalse);
    });

    test('a new day starts from nothing', () {
      final evening = DateTime(2026, 12, 17, 23, 30);
      final morning = DateTime(2026, 12, 18, 7);
      final spend = DailySpend(day: DailySpend.dayOf(evening), usd: 0.4);
      expect(spend.day, '2026-12-17');
      expect(spend.totalOn(evening), 0.4);
      expect(spend.totalOn(morning), 0);
      expect(spend.adding(evening, 0.1).usd, closeTo(0.5, 1e-9));
      final next = spend.adding(morning, 0.1);
      expect((next.day, next.usd), ('2026-12-18', 0.1));
    });
  });

  group('on the device', () {
    test('the setting and today\'s spend, one number per day', () async {
      SharedPreferences.setMockInitialValues({});
      var now = DateTime(2026, 12, 17, 10);
      final store = CostGatePrefs(clock: () => now);
      expect(await store.gate(), const CostGate());
      await store.saveGate(const CostGate(enabled: true, dailyLimitUsd: 1.25));
      expect(await store.gate(),
          const CostGate(enabled: true, dailyLimitUsd: 1.25));
      await store.addSpent(0.02);
      await store.addSpent(0.03);
      await store.addSpent(-1);
      expect(await store.spentToday(), closeTo(0.05, 1e-9));
      now = DateTime(2026, 12, 18, 8);
      expect(await store.spentToday(), 0);
      await store.addSpent(0.01);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {
        'ai_access.costGate.on',
        'ai_access.costGate.limitUsd',
        'ai_access.spend.day',
        'ai_access.spend.usd',
      });
      expect(prefs.getString('ai_access.spend.day'), '2026-12-18');
      expect(prefs.getDouble('ai_access.spend.usd'), 0.01);
    });

    test(
        'a limit under one cent, stored before the rule, reads as one cent '
        '(plan exploration-fixes, U19)', () async {
      SharedPreferences.setMockInitialValues({
        'ai_access.costGate.on': true,
        'ai_access.costGate.limitUsd': 0.001
      });
      expect(await CostGatePrefs().gate(),
          const CostGate(enabled: true, dailyLimitUsd: 0.01));
    });

    test('a broken limit reads as the default', () async {
      SharedPreferences.setMockInitialValues(
          {'ai_access.costGate.on': true, 'ai_access.costGate.limitUsd': -3.0});
      expect(await CostGatePrefs().gate(),
          const CostGate(enabled: true, dailyLimitUsd: 0.5));
    });
  });

  group('the gateway keeps today\'s spend', () {
    late CostGatePrefs costs;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      costs = CostGatePrefs(clock: () => DateTime(2026, 12, 17, 10));
    });

    PolicyGateway gateway(FakeProvider provider, String model,
            {CostGateStore? store}) =>
        PolicyGateway(
          consent: const FixedConsent(true),
          keys: MemoryKeyStore('sk'),
          models: FixedModels(model),
          provider: provider,
          costs: store ?? costs,
        );

    test('the reported cost, also when the answer then fails the check',
        () async {
      final provider = FakeProvider(costUsd: 0.004);
      await gateway(provider, 'paid/model').complete(visionRequest());
      expect(await costs.spentToday(), closeTo(0.004, 1e-12));
      provider.answer = {'name': 'n' * (defaultFieldLimit + 1)};
      await expectLater(
          gateway(provider, 'paid/model').complete(visionRequest()),
          throwsA(isA<AiInvalidOutput>()));
      expect(await costs.spentToday(), closeTo(0.008, 1e-12));
    });

    test(
        'an answer the client rejects (cut off, unreadable) counts at its estimate',
        () async {
      const info = AiModelInfo(
        id: 'paid/model',
        name: 'Paid',
        takesImages: true,
        structuredOutputs: true,
        promptUsdPerToken: 0.00001,
        completionUsdPerToken: 0.00005,
      );
      final provider = FakeProvider(list: const [info])
        ..completeFailure = const AiInvalidOutput();
      await expectLater(
          gateway(provider, 'paid/model').complete(visionRequest()),
          throwsA(isA<AiInvalidOutput>()));
      final expected = estimateCost(provider.lastRequest!, info).maxUsd;
      expect(await costs.spentToday(), closeTo(expected, 1e-12));
    });

    test('without a reported cost: the estimate from the model\'s prices',
        () async {
      const info = AiModelInfo(
        id: 'paid/model',
        name: 'Paid',
        takesImages: true,
        structuredOutputs: true,
        promptUsdPerToken: 0.00001,
        completionUsdPerToken: 0.00005,
      );
      final provider = FakeProvider(list: const [info]);
      final request = visionRequest();
      await gateway(provider, 'paid/model').complete(request);
      final expected = estimateCost(provider.lastRequest!, info).maxUsd;
      expect(await costs.spentToday(), closeTo(expected, 1e-12));
    });

    test('free models cost nothing; a failing store never costs the answer',
        () async {
      await gateway(FakeProvider(costUsd: 0.5), 'meta/muse-ember-1.1:free')
          .complete(visionRequest());
      expect(await costs.spentToday(), 0);
      final result = await gateway(FakeProvider(costUsd: 0.5), 'paid/model',
              store: _BrokenCosts())
          .complete(visionRequest());
      expect(result.json, {'ok': true});
    });
  });

  group('before a send', () {
    late List<String> result;

    Future<void> pump(WidgetTester tester,
        {Size size = const Size(390, 844),
        Locale locale = const Locale('en'),
        bool gateOn = true,
        double spent = 0,
        String model = 'paid/model',
        String? storyModel,
        Set<AiModelSlot> alsoSlots = const {},
        double? estimate = 0.02}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final today = DailySpend.dayOf(DateTime.now());
      SharedPreferences.setMockInitialValues({
        'ai_access.consent.version': 1,
        'ai_access.consent.givenAt': '2026-12-15T09:00:00.000Z',
        'ai_access.consent.provider': openRouterBaseUrl.toString(),
        'ai_access.costGate.on': gateOn,
        'ai_access.costGate.limitUsd': 0.01,
        'ai_access.spend.day': today,
        'ai_access.spend.usd': spent,
      });
      result = [];
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [
          consentStoreProvider.overrideWithValue(
              ConsentStore(provider: openRouterBaseUrl.toString())),
          modelSettingsProvider.overrideWithValue(ModelSettings(
              defaults: () async =>
                  '{"vision": "$model", "story": "${storyModel ?? model}"}')),
        ],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  key: const ValueKey('send'),
                  onPressed: () async => result.add(
                      '${await ensureAiSend(context, slot: AiModelSlot.vision, alsoSlots: alsoSlots, maxCostUsd: () async => estimate)}'),
                  child: const Text('send'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();
    }

    Future<void> hold(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(const ValueKey('parentGateHold')));
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('parentGateHold'))));
      for (var i = 0; i < 22; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await gesture.up();
      await tester.pumpAndSettle();
    }

    for (final (size, label) in _sizes) {
      for (final locale in const [Locale('en'), Locale('de')]) {
        final l10n = lookupAppLocalizations(locale);
        final name = '$label, ${locale.languageCode}';

        testWidgets(
            'over the limit: the parent gate says so; holding allows this '
            'send ($name)', (tester) async {
          await pump(tester, size: size, locale: locale);
          expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
          final limit = locale.languageCode == 'de' ? '0,01' : '0.01';
          expect(find.text(l10n.aiCostGateAction(limit)), findsOneWidget);
          await hold(tester);
          expect(result, ['true']);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('closing the gate sends nothing', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('parentGateCancel')));
      await tester.pumpAndSettle();
      expect(result, ['false']);
    });

    testWidgets('under the limit, switched off or a free model: no gate',
        (tester) async {
      await pump(tester, estimate: 0.005);
      expect(find.byKey(const ValueKey('parentGate')), findsNothing);
      expect(result, ['true']);
      await pump(tester, gateOn: false, spent: 3);
      expect(find.byKey(const ValueKey('parentGate')), findsNothing);
      expect(result, ['true']);
      await pump(tester, model: 'meta/muse-ember-1.1:free', spent: 3);
      expect(find.byKey(const ValueKey('parentGate')), findsNothing);
      expect(result, ['true']);
    });

    testWidgets(
        'two slots in one gate (plan one-tap-story): a paid one of them asks',
        (tester) async {
      const free = 'meta/muse-ember-1.1:free';
      // The vision model is free, the story model paid: the sum over the limit asks.
      await pump(tester,
          model: free,
          storyModel: 'paid/model',
          alsoSlots: {AiModelSlot.story});
      expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('parentGateCancel')));
      await tester.pumpAndSettle();
      expect(result, ['false']);
      // Without the story slot only the free vision model counts: no gate.
      await pump(tester, model: free, storyModel: 'paid/model');
      expect(find.byKey(const ValueKey('parentGate')), findsNothing);
      expect(result, ['true']);
      // Both free: no gate.
      await pump(tester,
          model: free, storyModel: free, alsoSlots: {AiModelSlot.story});
      expect(find.byKey(const ValueKey('parentGate')), findsNothing);
      expect(result, ['true']);
    });

    testWidgets('an unknown cost asks too', (tester) async {
      await pump(tester, estimate: null);
      expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
    });
  });

  group('the setting', () {
    Future<void> pump(WidgetTester tester, Size size, Locale locale,
        {Map<String, Object> prefs = const {}}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues(prefs);
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [
          aiConnectionProvider.overrideWith(_Connected.new),
          aiModelsProvider.overrideWith((ref) async => const <AiModelInfo>[]),
          consentStoreProvider.overrideWithValue(
              ConsentStore(provider: openRouterBaseUrl.toString())),
          modelSettingsProvider.overrideWithValue(ModelSettings(
              defaults: () async =>
                  '{"vision": "paid/model", "story": "paid/model"}')),
        ],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AiSettingsScreen(),
        ),
      ));
      await tester.pumpAndSettle();
    }

    for (final (size, label) in _sizes) {
      for (final locale in const [Locale('en'), Locale('de')]) {
        final l10n = lookupAppLocalizations(locale);
        final name = '$label, ${locale.languageCode}';
        final de = locale.languageCode == 'de';

        testWidgets(
            'off by default; on: the daily limit and today\'s spend '
            '($name)', (tester) async {
          await pump(tester, size, locale, prefs: {
            'ai_access.spend.day': DailySpend.dayOf(DateTime.now()),
            'ai_access.spend.usd': 0.12,
          });
          final toggle = find.byKey(const ValueKey('aiCostGateSwitch'));
          await tester.ensureVisible(toggle);
          await tester.pumpAndSettle();
          expect(find.text(l10n.aiCostGateSwitch), findsOneWidget);
          expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
          expect(find.byKey(const ValueKey('aiCostGateLimit')), findsNothing);
          expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48));

          await tester.tap(toggle);
          await tester.pumpAndSettle();
          final field = find.byKey(const ValueKey('aiCostGateLimit'));
          await tester.ensureVisible(field);
          await tester.pumpAndSettle();
          expect(find.text(de ? '0,50' : '0.50'), findsOneWidget);
          expect(find.text(l10n.aiCostGateSpentToday(de ? '0,12' : '0.12')),
              findsOneWidget);

          await tester.enterText(field, 'abc');
          await tester.pumpAndSettle();
          expect(find.text(l10n.aiCostGateLimitInvalid), findsOneWidget);
          // Under one cent: refused, the stored limit stays (plan exploration-fixes, U19).
          await tester.enterText(field, de ? '0,001' : '0.001');
          await tester.pumpAndSettle();
          expect(find.text(l10n.aiCostGateLimitTooSmall), findsOneWidget);
          expect(find.text(de ? 'Mindestens 0,01 USD' : 'At least 0.01 USD'),
              findsOneWidget);
          expect(await CostGatePrefs().gate(),
              const CostGate(enabled: true, dailyLimitUsd: 0.5));
          await tester.enterText(field, de ? '0,01' : '0.01');
          await tester.pumpAndSettle();
          expect(find.text(l10n.aiCostGateLimitTooSmall), findsNothing);
          expect(await CostGatePrefs().gate(),
              const CostGate(enabled: true, dailyLimitUsd: 0.01));
          await tester.enterText(field, de ? '1,25' : '1.25');
          await tester.pumpAndSettle();
          expect(find.text(l10n.aiCostGateLimitInvalid), findsNothing);
          expect(await CostGatePrefs().gate(),
              const CostGate(enabled: true, dailyLimitUsd: 1.25));
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
