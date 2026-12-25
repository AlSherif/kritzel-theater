// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/store_wiring.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/consent_store.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/provider_settings.dart';
import 'package:kritzel_theater/features/ai_access/gateway/presentation/ai_providers.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/data/secure_kritzel_ai_vault.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/domain/install_id.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/domain/kritzel_ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/presentation/kritzel_ai_providers.dart';
import 'package:material_ui/material_ui.dart';

import 'support/parent_gate.dart';
import 'support/quiet_hints.dart';
import 'support/start_app.dart';
import 'support/typing.dart';

/// Kritzel AI on a real device (iOS simulator, Android emulator; plan kritzel-ai-provider) with
/// the real secure storage and preferences, a fake key service and a fake OpenRouter (no
/// network): the first AI use in the store build without an own key (parent gate → Kritzel AI's
/// own consent → invite code → registration → ready), then the AI settings with the allowance
/// left as stories and "Disconnect Kritzel AI". Screenshots `kritzel-ai-consent-<locale>`,
/// `kritzel-ai-invite-<locale>`, `kritzel-ai-settings-<locale>`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();

  /// The fake OpenRouter: the Kritzel AI key's check and the model list.
  final openRouter = MockClient((request) async => switch (request.url.path) {
        '/api/v1/key' when request.headers['Authorization'] == 'Bearer $_key' =>
          http.Response(
              '{"data": {"label": "kritzel-install", "limit": 1.08, '
              '"limit_remaining": 1.08, "usage": 0, "is_free_tier": false}}',
              200,
              headers: {'content-type': 'application/json'}),
        '/api/v1/models' => http.Response('{"data": []}', 200,
            headers: {'content-type': 'application/json'}),
        _ => http.Response('{"error":{"code":401,"message":"No"}}', 401),
      });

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

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await waitFor(tester, finder, key);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Leaves the device as other tests expect it: no Kritzel AI, no consent, the default way.
  Future<void> clean() async {
    await SecureKritzelAiVault().clear();
    await ConsentStore(provider: kritzelAiId).withdraw();
    await ProviderSettings().choose(null);
  }

  for (final locale in const [Locale('en'), Locale('de')]) {
    testWidgets('the first AI use sets Kritzel AI up in ${locale.languageCode}',
        (tester) async {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final l10n = lookupAppLocalizations(locale);
      final language = locale.languageCode;
      await clean();
      addTearDown(clean);
      final service = _FakeKeyService();
      await binding.convertFlutterSurfaceToImage();
      // A harness button where a consumer's send button would be, in the app's wiring (the store
      // build: Kritzel AI is the default way without an own key).
      bool? allowed;
      await tester.pumpWidget(ProviderScope(
        overrides: [
          // The store build's wiring of Kritzel AI, as lib/main.dart brings it.
          ...storeOverrides(),
          keyServiceProvider.overrideWithValue(service),
          installAttestationProvider.overrideWithValue(_NoAttestation()),
          aiProviderProvider
              .overrideWithValue(OpenAiCompatibleProvider(http: openRouter)),
        ],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => FilledButton(
                  key: const ValueKey('send'),
                  onPressed: () async => allowed = await ensureAiSend(context,
                      slot: AiModelSlot.vision, maxCostUsd: () async => 0.01),
                  child: const Text('AI'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      await tapKey(tester, 'send');
      await passParentGate(tester);
      await waitFor(
          tester,
          find.byKey(const ValueKey('aiConsentDialog-managed')),
          'the Kritzel AI consent');
      expect(find.text(l10n.kritzelAiConsentWho), findsOneWidget);
      await binding.takeScreenshot('kritzel-ai-consent-$language');
      await tapKey(tester, 'aiConsentAgree');
      await waitFor(tester, find.byKey(const ValueKey('kritzelAiInviteField')),
          'the invite code');
      await typeInto(tester, find.byKey(const ValueKey('kritzelAiInviteField')),
          'TEST-CODE-01');
      await tester.pumpAndSettle();
      await binding.takeScreenshot('kritzel-ai-invite-$language');
      await tapKey(tester, 'kritzelAiInviteConfirm');
      final clock = Stopwatch()..start();
      while (allowed == null && clock.elapsed < const Duration(seconds: 20)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
      expect(allowed, isTrue);
      expect(service.codes, ['TEST-CODE-01']);
      final stored = await SecureKritzelAiVault().read();
      expect(stored.key, _key);
      expect(stored.installSecret, 'secret-integration');
      expect(stored.installId, isNotNull);
    });

    testWidgets(
        'the AI settings show the allowance and disconnect in '
        '${locale.languageCode}', (tester) async {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final l10n = lookupAppLocalizations(locale);
      await clean();
      addTearDown(clean);
      await SecureKritzelAiVault().saveInstallId(InstallId.random());
      await SecureKritzelAiVault()
          .saveRegistration(key: _key, installSecret: 's', monthly: true);
      await binding.convertFlutterSurfaceToImage();
      await pumpKritzelApp(tester, overrides: [
        keyServiceProvider.overrideWithValue(_FakeKeyService()),
        installAttestationProvider.overrideWithValue(_NoAttestation()),
        aiProviderProvider
            .overrideWithValue(OpenAiCompatibleProvider(http: openRouter)),
      ]);
      await tester.pumpAndSettle();
      await tapKey(tester, 'settings');
      await passParentGate(tester);
      await tapKey(tester, 'settingsAi');
      await waitFor(tester, find.text(l10n.kritzelAiStoriesLeftMonth(150)),
          'the allowance as stories');
      expect(find.text(l10n.aiWayTitle), findsOneWidget);
      await binding
          .takeScreenshot('kritzel-ai-settings-${locale.languageCode}');
      await tapKey(tester, 'kritzelAiDisconnect');
      await tapKey(tester, 'kritzelAiDisconnectConfirm');
      await waitFor(tester, find.text(l10n.kritzelAiNotSetUp), 'not set up');
      expect((await SecureKritzelAiVault().read()).key, isNull);
    });
  }
}

const _key = 'sk-or-v1-kritzel-integration';

final class _FakeKeyService implements KeyService {
  final codes = <String?>[];

  @override
  Future<String> challenge() async => 'challenge-integration';

  @override
  Future<Registration> register({
    required InstallId installId,
    required String platform,
    required AttestationProof attestation,
    String? inviteCode,
    String? installSecret,
  }) async {
    codes.add(inviteCode);
    return const Registration(
        key: _key,
        installSecret: 'secret-integration',
        allowance: Allowance(kind: 'invite', limitUsd: 1.08, monthly: true));
  }

  @override
  Future<Allowance> redeemInvite(
          {required InstallId installId,
          required String installSecret,
          required String inviteCode}) async =>
      const Allowance(kind: 'invite', limitUsd: 1.08, monthly: true);

  @override
  Future<void> deleteKey(
      {required InstallId installId, required String installSecret}) async {}

  @override
  Future<Allowance> confirmPurchase(
          {required InstallId installId,
          required String installSecret,
          required PurchaseStore store,
          required String verification}) async =>
      throw const KeyServiceFailure(404, 'not_found');
}

final class _NoAttestation implements InstallAttestation {
  @override
  String get platform => 'android';

  @override
  Future<AttestationProof> attest(String challenge) async =>
      const NoAttestation();
}
