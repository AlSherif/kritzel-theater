// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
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
import 'package:kritzel_theater/features/ai_access/purchases/data/manage_subscription_link.dart';
import 'package:kritzel_theater/features/ai_access/purchases/domain/store_purchases.dart';
import 'package:kritzel_theater/features/ai_access/purchases/presentation/purchases_providers.dart';
import 'package:kritzel_theater/features/ai_access/settings/presentation/free_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/parent_gate.dart';
import '../kritzel_ai/fakes.dart';
import '../support.dart';
import 'fake_store.dart';
import '../../../support/finding.dart';
import '../../../support/look_app.dart';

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

final class _RecordingLink extends ManageSubscriptionLink {
  final opened = <(StoreKind, String)>[];

  @override
  Future<bool> open(StoreKind store, {required String productId}) async {
    opened.add((store, productId));
    return true;
  }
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
  late FakeStore store;
  late _RecordingLink link;

  Future<void> pump(WidgetTester tester,
      {Size size = const Size(390, 844),
      Locale locale = const Locale('en'),
      bool purchases = true,
      String? periodEnd}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    service = FakeKeyService();
    vault = MemoryVault(KritzelAiCredentials(
        installId: InstallId.tryParse('3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d01'),
        key: 'sk-or-v1-install',
        installSecret: 's',
        monthly: true,
        periodEnd: periodEnd));
    store = FakeStore();
    link = _RecordingLink();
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
        aiProviderProvider.overrideWithValue(FakeProvider(
            info: const KeyInfo(
                limitUsd: 1.08, usageUsd: 0.5, remainingUsd: 0.58))),
        keyServiceProvider.overrideWithValue(service),
        installAttestationProvider.overrideWithValue(FakeAttestation()),
        kritzelAiVaultProvider.overrideWithValue(vault),
        kritzelAiConfigProvider.overrideWith((ref) async => KritzelAiConfig(
            serviceUrl: Uri.parse('https://keys.example.org'),
            purchases: purchases)),
        storePurchasesProvider.overrideWithValue(store),
        manageSubscriptionLinkProvider.overrideWithValue(link),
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
        home: const AiSettingsScreen(),
      )),
    ));
    await tester.pumpAndSettle();
  }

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

      testWidgets(
          'subscribe: the parent gate first, then the store, the service, the finish ($name)',
          (tester) async {
        await pump(tester, size: size, locale: locale);
        final subscribe = find.byKey(const ValueKey('kritzelAiSubscribe'));
        await tester.ensureVisible(subscribe);
        expect(actionSaying(l10n.kritzelAiSubscribe(150, '1,99 €')),
            findsOneWidget);
        expect(tester.getSize(subscribe).height, greaterThanOrEqualTo(48));
        expect(find.byKey(const ValueKey('kritzelAiRestore')), findsOneWidget);
        expect(find.byKey(const ValueKey('kritzelAiManageSubscription')),
            findsOneWidget);
        expect(tester.takeException(), isNull);

        await tapKey(tester, 'kritzelAiSubscribe');
        // The gate comes before the store's sheet.
        expect(find.byType(ParentGateDialog), findsOneWidget);
        expect(store.events, isEmpty);
        await passParentGate(tester);
        expect(store.events, ['buy kritzel_ai_monthly', 'finish jws-1']);
        expect(service.purchases, [(PurchaseStore.appStore, 'jws-1')]);
        expect(find.text(l10n.kritzelAiSubscribeDone), findsOneWidget);
        // The period the service confirmed shows as the running subscription.
        expect(
            find.byKey(const ValueKey('kritzelAiSubscribed')), findsOneWidget);
        expect(find.byKey(const ValueKey('kritzelAiSubscribe')), findsNothing);
      });

      testWidgets('subscribed: until when, and the store\'s page ($name)',
          (tester) async {
        await pump(tester, size: size, locale: locale, periodEnd: '2099-02-14');
        expect(
            find.byKey(const ValueKey('kritzelAiSubscribed')), findsOneWidget);
        expect(find.byKey(const ValueKey('kritzelAiSubscribe')), findsNothing);
        await tapKey(tester, 'kritzelAiManageSubscription');
        expect(link.opened, [(StoreKind.appStore, 'kritzel_ai_monthly')]);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a closed gate buys nothing', (tester) async {
    await pump(tester);
    await tapKey(tester, 'kritzelAiSubscribe');
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byType(ParentGateDialog), findsNothing);
    expect(store.events, isEmpty);
  });

  testWidgets(
      'a confirmation that fails leaves the purchase unfinished and says so',
      (tester) async {
    await pump(tester);
    service.answers.add(const KeyServiceFailure(503, 'unavailable'));
    await tapKey(tester, 'kritzelAiSubscribe');
    await passParentGate(tester);
    expect(store.finished, isEmpty);
    expect(find.byKey(const ValueKey('kritzelAiSubscriptionNotConfirmed')),
        findsOneWidget);
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.textContaining(l10n.kritzelAiSubscribeNotConfirmed),
        findsOneWidget);
  });

  testWidgets('restore re-sends the active subscription', (tester) async {
    await pump(tester);
    store.restored = [
      const StorePurchase(
          productId: 'kritzel_ai_monthly',
          state: PurchaseState.restored,
          verification: 'jws-active',
          needsFinish: false)
    ];
    final restore = find.byKey(const ValueKey('kritzelAiRestore'));
    await tester.ensureVisible(restore);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(restore);
      await Future<void>.delayed(const Duration(seconds: 4));
    });
    await tester.pumpAndSettle();
    expect(service.purchases, [(PurchaseStore.appStore, 'jws-active')]);
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l10n.kritzelAiRestoreDone), findsOneWidget);
  });

  testWidgets('purchases off: no row and no store asked', (tester) async {
    await pump(tester, purchases: false);
    expect(find.byKey(const ValueKey('kritzelAiSubscription')), findsNothing);
    await tapKey(tester, 'kritzelAiDisconnect');
    expect(find.byKey(const ValueKey('kritzelAiDisconnectSubscriptionNote')),
        findsNothing);
    expect(store.events, isEmpty);
  });

  testWidgets(
      'disconnect says it doesn\'t cancel the subscription, with the store\'s page',
      (tester) async {
    await pump(tester, periodEnd: '2099-02-14');
    await tapKey(tester, 'kritzelAiDisconnect');
    expect(find.byKey(const ValueKey('kritzelAiDisconnectSubscriptionNote')),
        findsOneWidget);
    await tapKey(tester, 'kritzelAiDisconnectManage');
    expect(link.opened, hasLength(1));
    await tapKey(tester, 'kritzelAiDisconnectConfirm');
    expect(service.calls.last, 'delete');
    expect(vault.credentials.key, isNull);
    expect(vault.credentials.installSecret, 's');
  });

  test('the store\'s subscription pages', () {
    expect(
        ManageSubscriptionLink.uriFor(StoreKind.appStore,
                productId: 'p', packageName: 'a.b')
            .toString(),
        'https://apps.apple.com/account/subscriptions');
    expect(
        ManageSubscriptionLink.uriFor(StoreKind.googlePlay,
                productId: 'kritzel_ai_monthly', packageName: 'a.b')
            .toString(),
        'https://play.google.com/store/account/subscriptions?sku=kritzel_ai_monthly&package=a.b');
  });
}
