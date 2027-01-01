// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/ai_access_store.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/model_settings.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/provider_settings.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/presentation/ai_providers.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/data/kritzel_ai_config.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/domain/install_id.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/domain/kritzel_ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/presentation/kritzel_ai_providers.dart';
import 'package:kritzel_theater/features/ai_access/settings/presentation/free_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/parent_gate.dart';
import '../support.dart';
import 'fakes.dart';
import '../../../support/finding.dart';
import '../../../support/look_app.dart';

/// The gateway's key store on the fake vault: the key Kritzel AI registered.
final class _VaultKeys implements KeyStore {
  _VaultKeys(this.vault);

  final MemoryVault vault;

  @override
  Future<String?> read() async => vault.credentials.key;

  @override
  Future<void> write(String key) async {}

  @override
  Future<void> delete() async {}
}

const _sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

void main() {
  final providers = File('assets/ai_access/providers.json').readAsStringSync();
  late FakeKeyService service;
  late MemoryVault vault;
  late FakeProvider openRouter;
  bool? sendAllowed;

  Future<void> pump(WidgetTester tester, Widget home,
      {Size size = const Size(390, 844),
      Locale locale = const Locale('en'),
      Map<String, Object> prefs = const {},
      KeyInfo info =
          const KeyInfo(limitUsd: 1.08, usageUsd: 0, remainingUsd: 1.08),
      bool monthly = true,
      KritzelAiCredentials? credentials}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(prefs);
    service = FakeKeyService();
    vault = MemoryVault(credentials ?? const KritzelAiCredentials());
    openRouter = FakeProvider(info: info);
    sendAllowed = null;
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        ...lookOverrides(),
        ...aiAccessStoreOverrides(),
        providerSettingsProvider.overrideWithValue(ProviderSettings(
            source: () async => providers,
            managedId: kritzelAiId,
            ownKeyStored: () async => false)),
        keyStoreProvider.overrideWith((ref) => _VaultKeys(vault)),
        aiProviderProvider.overrideWithValue(openRouter),
        keyServiceProvider.overrideWithValue(service),
        installAttestationProvider.overrideWithValue(FakeAttestation()),
        kritzelAiVaultProvider.overrideWithValue(vault),
        kritzelAiConfigProvider.overrideWith((ref) async =>
            KritzelAiConfig(serviceUrl: Uri.parse('https://keys.example.org'))),
        modelSettingsProvider.overrideWithValue(ModelSettings(
            defaults: () async =>
                '{"vision": "google/gemini-3.1-flash-lite", "story": "google/gemini-3.1-flash-lite", '
                '"writer": "google/gemini-3.1-flash-lite"}')),
        aiAllowsFreeModelsProvider.overrideWith((ref) async => false),
      ],
      child: withLook(MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      )),
    ));
    await tester.pumpAndSettle();
  }

  Widget sendButton() => Scaffold(
        body: Center(
          child: Builder(
            builder: (context) => FilledButton(
              key: const ValueKey('send'),
              onPressed: () async => sendAllowed = await ensureAiSend(context,
                  slot: AiModelSlot.vision, maxCostUsd: () async => 0.01),
              child: const Text('Find figures with the AI'),
            ),
          ),
        ),
      );

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  for (final (size, label) in _sizes) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      final l10n = lookupAppLocalizations(locale);
      final name = '$label, ${locale.languageCode}';

      testWidgets('the settings: Kritzel AI chosen, not set up yet ($name)',
          (tester) async {
        await pump(tester, const AiSettingsScreen(),
            size: size, locale: locale);
        expect(saying(l10n.aiWayTitle), findsOneWidget);
        expect(saying(l10n.aiWayKritzelHint), findsOneWidget);
        expect(saying(l10n.aiWayOwn), findsOneWidget);
        expect(saying(l10n.kritzelAiNotSetUp), findsOneWidget);
        final setUp = find.byKey(const ValueKey('kritzelAiSetUp'));
        await tester.ensureVisible(setUp);
        expect(tester.getSize(setUp).height, greaterThanOrEqualTo(48));
        // The own account's connect buttons are not shown for Kritzel AI.
        expect(find.byKey(const ValueKey('aiConnect')), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
          'the settings: ready, about 150 stories left this month ($name)',
          (tester) async {
        await pump(tester, const AiSettingsScreen(),
            size: size,
            locale: locale,
            credentials: KritzelAiCredentials(
                installId: InstallId.random(),
                key: 'sk-or-v1-install',
                installSecret: 's',
                monthly: true));
        expect(saying(l10n.kritzelAiReady), findsOneWidget);
        expect(saying(l10n.kritzelAiStoriesLeftMonth(150)), findsOneWidget);
        expect(saying(l10n.kritzelAiCleanUpNote(12)), findsOneWidget);
        for (final key in ['kritzelAiInvite', 'kritzelAiDisconnect']) {
          final button = find.byKey(ValueKey(key));
          await tester.ensureVisible(button);
          expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        }
        expect(openRouter.calls, contains('checkKey sk-or-v1-install'));
        expect(tester.takeException(), isNull);
      });

      testWidgets(
          'first use: gate, Kritzel AI consent, invite code, registration '
          '($name)', (tester) async {
        await pump(tester, sendButton(), size: size, locale: locale);
        await tapKey(tester, 'send');
        await passParentGate(tester);
        // Its own consent text names the project and OpenRouter.
        expect(find.byKey(const ValueKey('aiConsentDialog-managed')),
            findsOneWidget);
        expect(saying(l10n.kritzelAiConsentWho), findsOneWidget);
        await tapKey(tester, 'aiConsentAgree');
        expect(find.byKey(const ValueKey('kritzelAiInviteDialog')),
            findsOneWidget);
        await tester.enterText(
            find.byKey(const ValueKey('kritzelAiInviteField')), 'ABCD-EFGH-JK');
        await tester.pumpAndSettle();
        await tapKey(tester, 'kritzelAiInviteConfirm');
        expect(sendAllowed, isTrue);
        expect(service.registrations.single.inviteCode, 'ABCD-EFGH-JK');
        expect(vault.credentials.key, 'sk-or-v1-install');
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
      'first use without a code on a device that can\'t be checked: '
      'the message, nothing stored', (tester) async {
    await pump(tester, sendButton());
    service.answers.add(const KeyServiceFailure(403, 'attestation_required'));
    await tapKey(tester, 'send');
    await passParentGate(tester);
    await tapKey(tester, 'aiConsentAgree');
    await tapKey(tester, 'kritzelAiInviteSkip');
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.byKey(const ValueKey('kritzelAiError-deviceNotChecked')),
        findsOneWidget);
    expect(saying(l10n.kritzelAiErrorDevice), findsOneWidget);
    expect(service.registrations.single.inviteCode, isNull);
    await tapKey(tester, 'kritzelAiErrorOk');
    expect(sendAllowed, isFalse);
    expect(vault.credentials.key, isNull);
  });

  testWidgets('a set-up Kritzel AI sends at once after its consent',
      (tester) async {
    await pump(tester, sendButton(),
        prefs: {
          'ai_access.consent.kritzel-ai.version': 1,
          'ai_access.consent.kritzel-ai.givenAt': '2026-12-25T09:00:00.000Z',
        },
        credentials: KritzelAiCredentials(
            installId: InstallId.random(), key: 'k', installSecret: 's'));
    await tapKey(tester, 'send');
    expect(sendAllowed, isTrue);
    expect(find.byKey(const ValueKey('parentGate')), findsNothing);
    expect(service.calls, isEmpty);
  });

  testWidgets(
      'the settings set Kritzel AI up; the allowance used up offers the own '
      'account', (tester) async {
    await pump(tester, const AiSettingsScreen(),
        info: const KeyInfo(limitUsd: 1.08, usageUsd: 1.08, remainingUsd: 0));
    await tapKey(tester, 'kritzelAiSetUp');
    // Behind the settings hub's gate already: the consent comes first.
    await tapKey(tester, 'aiConsentAgree');
    await tapKey(tester, 'kritzelAiInviteSkip');
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(saying(l10n.kritzelAiUsedUpMonth), findsOneWidget);
    await tapKey(tester, 'kritzelAiUseOwn');
    // The own account's card (the fake key store answers a key for either way).
    expect(saying(l10n.aiConnected), findsOneWidget);
    expect(saying(l10n.kritzelAiReady), findsNothing);
    expect(
        await SharedPreferences.getInstance()
            .then((p) => p.getString('ai_access.provider')),
        'openrouter-own');
  });

  testWidgets('an invite code from the settings; disconnect forgets the key',
      (tester) async {
    await pump(tester, const AiSettingsScreen(),
        monthly: false,
        info: const KeyInfo(limitUsd: 0.05, usageUsd: 0.0, remainingUsd: 0.05),
        credentials: KritzelAiCredentials(
            installId: InstallId.random(),
            key: 'k',
            installSecret: 's',
            monthly: false));
    final l10n = lookupAppLocalizations(const Locale('en'));
    // 0.05 USD of a one-off allowance: under ten stories, not "this month".
    expect(saying(l10n.kritzelAiFewStoriesLeft), findsOneWidget);
    await tapKey(tester, 'kritzelAiInvite');
    await tester.enterText(
        find.byKey(const ValueKey('kritzelAiInviteField')), 'CODE');
    await tester.pumpAndSettle();
    await tapKey(tester, 'kritzelAiInviteConfirm');
    expect(service.calls, ['invite CODE']);
    expect(saying(l10n.kritzelAiInviteRedeemed), findsOneWidget);
    await tapKey(tester, 'kritzelAiDisconnect');
    // Purchases are off: no subscription note in the dialog.
    expect(find.byKey(const ValueKey('kritzelAiDisconnectSubscriptionNote')),
        findsNothing);
    await tapKey(tester, 'kritzelAiDisconnectConfirm');
    expect(service.calls.last, 'delete');
    expect(vault.credentials.key, isNull);
    expect(vault.credentials.installSecret, 's');
    expect(saying(l10n.kritzelAiNotSetUp), findsOneWidget);
  });

  test('a used-up credit with Kritzel AI reads as this month\'s allowance', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(
        aiProblemMessage(l10n, AiProblem.noCredit, 'en',
            allowance: AiAllowanceUse.allowance),
        "This month's AI allowance is used up. A grown-up can connect your own "
        'OpenRouter account in the AI settings.');
    expect(
        aiProblemMessage(l10n, AiProblem.noCredit, 'en',
            allowance: AiAllowanceUse.subscribable),
        l10n.kritzelAiAllowanceUsedUpSubscribe);
    expect(
        aiProblemMessage(l10n, AiProblem.noCredit, 'en'), l10n.aiErrorNoCredit);
    expect(aiProblemNeedsSettings(AiProblem.noCredit), isTrue);
  });
}
