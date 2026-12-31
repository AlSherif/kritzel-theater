// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/consent_store.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_connection.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_provider_definition.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/ai_access/gateway/presentation/ai_providers.dart';
import 'package:kritzel_theater/features/ai_access/gateway/presentation/ai_send_notice.dart';
import 'package:kritzel_theater/features/ai_access/gateway/presentation/consent_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';
import '../../support/parent_gate.dart';
import '../../support/finding.dart';
import '../../support/look_app.dart';

const _sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

/// The same model id with prices that make a request cost a few cents.
const _pricey = AiModelInfo(
  id: 'google/gemini-3.1-flash-lite',
  name: 'Gemini',
  takesImages: true,
  structuredOutputs: true,
  promptUsdPerToken: 0.00001,
  completionUsdPerToken: 0.00005,
);

const _gemini = AiModelInfo(
  id: 'google/gemini-3.1-flash-lite',
  name: 'Gemini',
  takesImages: true,
  structuredOutputs: true,
  promptUsdPerToken: 0.00000025,
  completionUsdPerToken: 0.0000015,
);

/// The consent dialog, `ensureAiConsent` and the send notice (plan parent-consent T2).
void main() {
  const openRouter = openRouterOwnId;
  late List<String> result;

  Future<void> pump(
    WidgetTester tester,
    Widget Function(BuildContext context) body, {
    Size size = const Size(390, 844),
    Locale locale = const Locale('en'),
    Map<String, Object> prefs = const {},
    List<Object> overrides = const [],
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(prefs);
    result = [];
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        ...lookOverrides(),
        consentStoreProvider.overrideWithValue(ConsentStore(
            provider: openRouter, now: () => DateTime(2026, 12, 15, 10))),
        ...overrides.cast(),
      ],
      child: withLook(MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Builder(builder: body)),
      )),
    ));
    await tester.pumpAndSettle();
  }

  Widget opener(BuildContext context, Future<bool> Function() action) => Center(
        child: FilledButton(
          key: const ValueKey('open'),
          onPressed: () async => result.add('${await action()}'),
          child: const Text('open'),
        ),
      );

  Future<bool> stored() =>
      ConsentStore(provider: openRouter).hasCurrentConsent();

  for (final (size, label) in _sizes) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      final l10n = lookupAppLocalizations(locale);
      final name = '$label, ${locale.languageCode}';

      testWidgets('the consent dialog shows every point and agrees ($name)',
          (tester) async {
        await pump(tester,
            (context) => opener(context, () => askForAiConsent(context)),
            size: size, locale: locale);
        await tester.tap(find.byKey(const ValueKey('open')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('aiConsentDialog')), findsOneWidget);
        for (final text in [
          l10n.aiConsentTitle,
          l10n.aiConsentIntro,
          l10n.aiConsentWhat,
          l10n.aiConsentWho,
          l10n.aiConsentWhen,
          l10n.aiConsentCost,
          l10n.aiConsentWithdraw,
          l10n.aiConsentPolicy,
        ]) {
          final found = saying(text);
          await tester.ensureVisible(found);
          expect(found, findsOneWidget);
        }
        // The buttons come after the points, in the scrolling content (plan
        // exploration-fixes, U23).
        final pointsEnd = [
          l10n.aiConsentWhat,
          l10n.aiConsentWho,
          l10n.aiConsentWhen,
        ].map((t) => tester.getRect(saying(t)).bottom).reduce(math.max);
        for (final key in ['aiConsentAgree', 'aiConsentNotNow']) {
          final button = find.byKey(ValueKey(key));
          // "Agree" is the dialog's primary action, "Not now" a secondary one (the design
          // system's sizes: 64 and 48 points).
          expect(tester.getSize(button).height,
              greaterThanOrEqualTo(key == 'aiConsentAgree' ? 64 : 48));
          expect(tester.getRect(button).top, greaterThan(pointsEnd),
              reason: '$key after the three points');
          expect(
              find.ancestor(
                  of: button, matching: find.byType(SingleChildScrollView)),
              findsOneWidget,
              reason: '$key scrolls with the points');
        }
        expect(tester.takeException(), isNull);
        await tester
            .ensureVisible(find.byKey(const ValueKey('aiConsentAgree')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('aiConsentAgree')));
        await tester.pumpAndSettle();
        expect(result, ['true']);
        expect(await stored(), isTrue);
      });

      testWidgets('the AI settings show the consent row ($name)',
          (tester) async {
        await pump(tester, (_) => const AiSettingsScreen(),
            size: size,
            locale: locale,
            overrides: [
              aiConnectionProvider.overrideWith(
                  () => _StaticConnection(const AiDisconnected())),
            ]);
        final notGiven = saying(l10n.aiConsentNotGiven);
        await tester.ensureVisible(notGiven);
        expect(notGiven, findsOneWidget);
        final give = find.byKey(const ValueKey('aiConsentGive'));
        expect(tester.getSize(give).height, greaterThanOrEqualTo(48));
        await tester.tap(give);
        await tester.pumpAndSettle();
        await tester
            .ensureVisible(find.byKey(const ValueKey('aiConsentAgree')));
        await tester.tap(find.byKey(const ValueKey('aiConsentAgree')));
        await tester.pumpAndSettle();
        final given = saying(l10n.aiConsentGiven(DateTime(2026, 12, 15)));
        await tester.ensureVisible(given);
        expect(given, findsOneWidget);
        final withdraw = find.byKey(const ValueKey('aiConsentWithdraw'));
        expect(tester.getSize(withdraw).height, greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
        await tester.tap(withdraw);
        await tester.pumpAndSettle();
        expect(saying(l10n.aiConsentNotGiven), findsOneWidget);
        expect(await stored(), isFalse);
      });

      testWidgets(
          'the send notice under a cent, with a range, without consent, '
          'offline ($name)', (tester) async {
        final language = locale.toLanguageTag();
        final request = visionRequest(maxOutputTokens: 1000);
        CostEstimate expected(AiModelInfo model) => estimateCost(
            visionRequest(
                maxOutputTokens: 1000,
                instructions:
                    AudienceRules.child.systemMessage(request.instructions)),
            model);
        expect(expected(_gemini).maxUsd, lessThan(0.01));
        expect(expected(_pricey).minUsd, greaterThan(0.01));
        for (final (consent, provider, text) in [
          (
            true,
            FakeProvider(list: [_gemini]),
            '${l10n.aiSendNoticePictures(1)} ${l10n.aiSendNoticeCostUnderCent}'
          ),
          (
            true,
            FakeProvider(list: [_pricey]),
            '${l10n.aiSendNoticePictures(1)} ${costLine(l10n, expected(_pricey), language)}'
          ),
          // No consent yet: nothing is fetched, the cost is unknown.
          (
            false,
            FakeProvider(list: [_gemini]),
            '${l10n.aiSendNoticePictures(1)} ${l10n.aiSendNoticeCostUnknown}'
          ),
          (
            true,
            FakeProvider(failure: const AiOffline()),
            '${l10n.aiSendNoticePictures(1)} ${l10n.aiSendNoticeCostUnknown}'
          ),
        ]) {
          await pump(
              tester,
              (_) => Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(children: [
                      AiSendNotice(request),
                      AiSendNotice(visionRequest(parts: const [AiText('Hi')])),
                    ]),
                  ),
              size: size,
              locale: locale,
              overrides: [
                aiGatewayProvider.overrideWithValue(PolicyGateway(
                  consent: FixedConsent(consent),
                  keys: MemoryKeyStore('sk'),
                  models: FixedModels(_gemini.id),
                  provider: provider,
                )),
              ]);
          expect(saying(text), findsOneWidget);
          expect(find.textContaining(l10n.aiSendNoticeText), findsOneWidget);
          if (!consent) expect(provider.calls, isEmpty);
          expect(tester.takeException(), isNull);
        }
      });
    }
  }

  testWidgets(
      'the send notice estimates once for a request rebuilt with the same '
      'content, and again when it changes', (tester) async {
    final gateway = _CountingGateway();
    late StateSetter rebuild;
    var images = 1;
    await pump(
        tester,
        (_) => StatefulBuilder(builder: (context, setState) {
              rebuild = setState;
              // A new request on every build, as a consumer would make it.
              return AiSendNotice(visionRequest(parts: [
                for (var i = 0; i < images; i++)
                  AiImage(Uint8List(8), 'image/jpeg'),
              ]));
            }),
        overrides: [aiGatewayProvider.overrideWithValue(gateway)]);
    expect(gateway.estimates, 1);
    final first = tester
        .widget<Text>(find.byKey(const ValueKey('aiSendNoticeText')))
        .data;
    expect(first, contains('0.01 to 0.02 USD'));
    for (var i = 0; i < 3; i++) {
      rebuild(() {});
      await tester.pump();
      // The cost stays while nothing changed.
      expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('aiSendNoticeText')))
              .data,
          first);
    }
    expect(gateway.estimates, 1);
    rebuild(() => images = 2);
    await tester.pumpAndSettle();
    expect(gateway.estimates, 2);
  });

  testWidgets(
      'the estimated notice names the pictures, sums nothing itself and '
      'estimates again when its key changes', (tester) async {
    var calls = 0;
    late StateSetter rebuild;
    var key = 1;
    await pump(
        tester,
        (_) => StatefulBuilder(builder: (context, setState) {
              rebuild = setState;
              return AiSendNotice.estimated(
                pictures: 3,
                estimateKey: key,
                estimate: () async {
                  calls++;
                  return const CostEstimate(minUsd: 0.012, maxUsd: 0.031);
                },
              );
            }));
    final text = tester
        .widget<Text>(find.byKey(const ValueKey('aiSendNoticeText')))
        .data!;
    expect(text, contains('3 pictures'));
    expect(text, contains('0.01 to 0.03 USD'));
    rebuild(() {});
    await tester.pumpAndSettle();
    expect(calls, 1);
    rebuild(() => key = 2);
    await tester.pumpAndSettle();
    expect(calls, 2);
  });

  test('the cost line: under a cent, whole cents, one value when equal', () {
    final en = lookupAppLocalizations(const Locale('en'));
    final de = lookupAppLocalizations(const Locale('de'));
    String line(
            AppLocalizations l10n, double min, double max, String language) =>
        costLine(l10n, CostEstimate(minUsd: min, maxUsd: max), language);
    expect(line(en, 0.00042, 0.0019, 'en'),
        'Estimated cost on your OpenRouter account: less than 1 cent.');
    expect(line(de, 0.00042, 0.0099, 'de'),
        'Geschätzte Kosten auf deinem OpenRouter-Konto: weniger als 1 Cent.');
    expect(line(en, 0.0204, 0.0496, 'en'),
        'Estimated cost on your OpenRouter account: about 0.02 to 0.05 USD.');
    expect(line(de, 0.0204, 0.0496, 'de'),
        'Geschätzte Kosten auf deinem OpenRouter-Konto: etwa 0,02 bis 0,05 USD.');
    // Equal after rounding: one value.
    expect(line(en, 0.031, 0.034, 'en'),
        'Estimated cost on your OpenRouter account: about 0.03 USD.');
    // A lower bound below half a cent shows as 1 cent.
    expect(line(en, 0.002, 0.012, 'en'),
        'Estimated cost on your OpenRouter account: about 0.01 USD.');
    expect(line(de, 1.5, 12.345, 'de'),
        'Geschätzte Kosten auf deinem OpenRouter-Konto: etwa 1,50 bis 12,35 USD.');
  });

  testWidgets('"Not now" stores nothing', (tester) async {
    await pump(
        tester, (context) => opener(context, () => askForAiConsent(context)));
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('aiConsentNotNow')));
    await tester.tap(find.byKey(const ValueKey('aiConsentNotNow')));
    await tester.pumpAndSettle();
    expect(result, ['false']);
    expect(await stored(), isFalse);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });

  group('ensureAiConsent', () {
    testWidgets('with the current consent: true at once, nothing shown',
        (tester) async {
      await pump(
          tester, (context) => opener(context, () => ensureAiConsent(context)),
          prefs: {
            'ai_access.consent.version': 1,
            'ai_access.consent.givenAt': '2026-12-15T09:00:00.000Z',
            'ai_access.consent.provider': openRouter,
          });
      await tester.tap(find.byKey(const ValueKey('open')));
      await tester.pumpAndSettle();
      expect(result, ['true']);
      expect(find.byKey(const ValueKey('parentGate')), findsNothing);
      expect(find.byKey(const ValueKey('aiConsentDialog')), findsNothing);
    });

    Future<void> passGate(WidgetTester tester) async {
      expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
      expect(saying('Allow sending to OpenRouter?'), findsOneWidget);
      await passParentGate(tester);
    }

    testWidgets('without it: parent gate, then the consent; agree → true',
        (tester) async {
      await pump(
          tester, (context) => opener(context, () => ensureAiConsent(context)));
      await tester.tap(find.byKey(const ValueKey('open')));
      await tester.pumpAndSettle();
      await passGate(tester);
      expect(find.byKey(const ValueKey('aiConsentDialog')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('aiConsentAgree')));
      await tester.tap(find.byKey(const ValueKey('aiConsentAgree')));
      await tester.pumpAndSettle();
      expect(result, ['true']);
      expect(await stored(), isTrue);
    });

    testWidgets('"Not now" → false, nothing stored', (tester) async {
      await pump(
          tester, (context) => opener(context, () => ensureAiConsent(context)));
      await tester.tap(find.byKey(const ValueKey('open')));
      await tester.pumpAndSettle();
      await passGate(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('aiConsentNotNow')));
      await tester.tap(find.byKey(const ValueKey('aiConsentNotNow')));
      await tester.pumpAndSettle();
      expect(result, ['false']);
      expect(await stored(), isFalse);
    });

    testWidgets('the parent gate closed → false, no consent dialog',
        (tester) async {
      await pump(
          tester, (context) => opener(context, () => ensureAiConsent(context)));
      await tester.tap(find.byKey(const ValueKey('open')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('parentGateCancel')));
      await tester.pumpAndSettle();
      expect(result, ['false']);
      expect(find.byKey(const ValueKey('aiConsentDialog')), findsNothing);
      expect(await stored(), isFalse);
    });

    testWidgets('a consent for another provider asks again', (tester) async {
      await pump(
          tester, (context) => opener(context, () => ensureAiConsent(context)),
          prefs: {
            'ai_access.consent.version': 1,
            'ai_access.consent.givenAt': '2026-12-15T09:00:00.000Z',
            'ai_access.consent.provider': 'https://ai.example.org/v1',
          });
      await tester.tap(find.byKey(const ValueKey('open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
    });
  });
}

/// A gateway that counts its estimates.
class _CountingGateway implements AiGateway {
  var estimates = 0;

  @override
  Future<AiResult> complete(AiRequest request) => throw UnimplementedError();

  @override
  Future<CostEstimate?> estimate(AiRequest request) async {
    estimates++;
    return const CostEstimate(minUsd: 0.01, maxUsd: 0.02);
  }
}

/// A connection in a fixed state.
class _StaticConnection extends AiConnectionNotifier {
  _StaticConnection(this.initial);

  final AiConnectionState initial;

  @override
  Future<AiConnectionState> build() async => initial;
}
