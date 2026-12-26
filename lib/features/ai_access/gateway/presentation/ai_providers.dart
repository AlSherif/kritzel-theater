// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../safety/safety.dart';
import '../data/audience_prefs.dart';
import '../data/consent_store.dart';
import '../data/cost_gate_prefs.dart';
import '../data/in_app_browser.dart';
import '../data/mail_drafts.dart';
import '../data/model_settings.dart';
import '../data/open_ai_compatible_provider.dart';
import '../data/pkce_login.dart';
import '../data/provider_settings.dart';
import '../data/secure_key_store.dart';
import '../domain/ai_connection.dart';
import '../domain/ai_ports.dart';
import '../domain/ai_model.dart';
import '../domain/ai_provider_definition.dart'
    show AiProviderDefinition, openRouterOwnId;
import '../domain/consent.dart';
import '../domain/cost_gate.dart';
import '../domain/policy_gateway.dart';
import 'managed_ai_access.dart';

/// The provider definitions and the chosen one (plan provider-port); in a build that wires a
/// managed way (Kritzel AI) it is the default while no own key is stored (plan kritzel-ai-provider).
final providerSettingsProvider = Provider<ProviderSettings>((ref) {
  final managed = ref.watch(managedAiAccessProvider);
  return ProviderSettings(
    managedId: managed?.providerId,
    ownKeyStored: () async => await SecureKeyStore().read() != null,
  );
});

/// The provider requests go to: the chosen definition's [OpenAiCompatibleProvider] (tests
/// override it with one on a fake HTTP client), with the reasoning effort per model from the
/// bundled model settings.
final aiProviderProvider = Provider<AiProvider>((ref) {
  final settings = ref.watch(providerSettingsProvider);
  final efforts = ref.watch(modelSettingsProvider);
  final provider = ChosenProvider(
    settings.current,
    (definition) => OpenAiCompatibleProvider.onDevice(definition,
        reasoningEffort: efforts.reasoningEffortFor),
    release: (adapter) {
      if (adapter is OpenAiCompatibleProvider) adapter.close();
    },
  );
  ref.onDispose(provider.close);
  return provider;
});

/// Where the key is kept: the device's secure storage, in the chosen definition's entry (tests
/// override it).
final keyStoreProvider = Provider<KeyStore>((ref) {
  final settings = ref.watch(providerSettingsProvider);
  return SecureKeyStore(null, () async => (await settings.current()).keyEntry);
});

/// The model per slot (parent's choice over the bundled default).
final modelSettingsProvider = Provider<ModelSettings>((ref) => ModelSettings());

/// The model per slot as the AI settings read and change it (review G4: the port, not the
/// `data/` class; tests override [modelSettingsProvider]).
final modelPreferencesProvider =
    Provider<ModelPreferences>((ref) => ref.watch(modelSettingsProvider));

/// The chosen provider's definition and models, read-only (review G4: no way to the raw
/// [AiProvider], whose `send` skips the consent, the language check, the limits and the cost
/// gate; tests override [aiProviderProvider]). A view that forwards only the catalog, so no cast
/// leads back to `send`.
final aiModelCatalogProvider = Provider<AiModelCatalog>(
    (ref) => _ModelCatalogView(ref.watch(aiProviderProvider)));

final class _ModelCatalogView implements AiModelCatalog {
  const _ModelCatalogView(this._provider);

  final AiProvider _provider;

  @override
  Future<AiProviderDefinition> definition() => _provider.definition();

  @override
  Future<List<AiModelInfo>> models() => _provider.models();
}

/// The parent's consent for the provider requests go to, by its id, with that provider's consent
/// text version (a managed way has its own; tests override it).
final consentStoreProvider = Provider<ConsentStore>((ref) {
  final settings = ref.watch(providerSettingsProvider);
  final managed = ref.watch(managedAiAccessProvider);
  return ConsentStore.of(settings.currentId,
      versionOf: (provider) => managed != null && provider == managed.providerId
          ? managed.consentVersion
          : consentVersion);
});

/// Whether the parent has given the current consent, for the other parts (review G4: the port,
/// not the store; tests override [consentStoreProvider]). A view that forwards only the check, so
/// no cast leads back to giving or withdrawing the consent.
final consentCheckProvider = Provider<ConsentCheck>(
    (ref) => _ConsentCheckView(ref.watch(consentStoreProvider)));

final class _ConsentCheckView implements ConsentCheck {
  const _ConsentCheckView(this._store);

  final ConsentCheck _store;

  @override
  Future<bool> hasCurrentConsent() => _store.hasCurrentConsent();
}

/// The way requests go now (the chosen provider's id), with the action that changes it: the AI
/// settings' "How the app reaches the AI" (plan kritzel-ai-provider).
class AiWayNotifier extends AsyncNotifier<String> {
  @override
  Future<String> build() => ref.watch(providerSettingsProvider).currentId();

  /// Chooses the way [providerId]; the connection, the consent and "AI available" are read
  /// again for it.
  Future<void> choose(String providerId) async {
    await future.catchError((Object _) => openRouterOwnId);
    await ref.read(providerSettingsProvider).choose(providerId);
    state = AsyncData(await ref.read(providerSettingsProvider).currentId());
    ref.invalidate(aiConnectionProvider);
    ref.invalidate(aiConsentProvider);
    ref
      ..invalidate(aiAccountConnectedProvider)
      ..invalidate(aiNeedsSetUpProvider);
  }
}

/// The way requests go now.
final aiWayProvider =
    AsyncNotifierProvider<AiWayNotifier, String>(AiWayNotifier.new);

/// Whether requests go through the managed way's allowance (Kritzel AI) rather than a key of the
/// family's own: its "used up" reads as the allowance's (plan kritzel-ai-provider).
final aiAllowanceInUseProvider = FutureProvider<bool>((ref) async {
  final managed = ref.watch(managedAiAccessProvider);
  if (managed == null) return false;
  try {
    return await ref.watch(aiWayProvider.future) == managed.providerId;
  } on Object {
    return false;
  }
});

/// Whether the managed way offers a subscription when its allowance is used up (plan
/// subscription); false without a managed way or while purchases are off.
final aiSubscriptionOfferedProvider = FutureProvider<bool>((ref) async {
  final managed = ref.watch(managedAiAccessProvider);
  if (managed == null) return false;
  try {
    return await managed.offersSubscription();
  } on Object {
    return false;
  }
});

/// The in-app browser for the login (tests override it).
final inAppBrowserProvider =
    Provider<InAppBrowser>((ref) => const InAppBrowser());

/// Where "Report this" opens its mail draft (tests override it).
final mailDraftsProvider = Provider<MailDrafts>((ref) => const MailDrafts());

/// The cost gate's setting and today's spend (tests override it).
final costGateStoreProvider = Provider<CostGateStore>((ref) => CostGatePrefs());

/// What the AI cost today, as the cost gate counts it (the AI settings' cost card).
final aiSpentTodayProvider = FutureProvider.autoDispose<double>(
    (ref) => ref.watch(costGateStoreProvider).spentToday());

/// The parent's audience setting (plan audience-setting; tests override it).
final audiencePrefsProvider = Provider<AudiencePrefs>((ref) => AudiencePrefs());

/// The one gateway for AI requests (ADR-0016); consumers use it in their `data/` adapters.
final aiGatewayProvider = Provider<AiGateway>((ref) => PolicyGateway(
      consent: ref.watch(consentStoreProvider),
      keys: ref.watch(keyStoreProvider),
      models: ref.watch(modelSettingsProvider),
      provider: ref.watch(aiProviderProvider),
      costs: ref.watch(costGateStoreProvider),
      audience: ref.watch(audiencePrefsProvider),
      words: ref.watch(wordListSourceProvider),
      fineWords: ref.watch(fineWordsProvider),
    ));

/// The audience setting as the AI settings show it ("Who are the stories for?"), with the actions
/// that change it. The gateway reads the stored setting itself for each request.
class CurrentAudienceNotifier extends AsyncNotifier<AudienceRules> {
  AudiencePrefs get _prefs => ref.read(audiencePrefsProvider);

  @override
  Future<AudienceRules> build() => ref.watch(audiencePrefsProvider).rules();

  /// Chooses [audience]; the extra rules stay.
  Future<void> setAudience(AiAudience audience) async {
    final before = await future.catchError((Object _) => AudienceRules.child);
    await _prefs.saveAudience(audience);
    state = AsyncData(AudienceRules(audience, extraRules: before.extraRules));
  }

  /// Sets the parent's extra rules (an empty text: none).
  Future<void> setExtraRules(String text) async {
    final before = await future.catchError((Object _) => AudienceRules.child);
    await _prefs.saveExtraRules(text);
    state = AsyncData(AudienceRules(before.audience, extraRules: text));
  }
}

/// The parent's audience setting (young children unless a parent chose otherwise).
final currentAudienceProvider =
    AsyncNotifierProvider<CurrentAudienceNotifier, AudienceRules>(
        CurrentAudienceNotifier.new);

/// The cost gate as the AI settings show it, with the actions that change it.
class AiCostGateNotifier extends AsyncNotifier<CostGate> {
  CostGateStore get _store => ref.read(costGateStoreProvider);

  @override
  Future<CostGate> build() => ref.watch(costGateStoreProvider).gate();

  /// Switches the gate on or off.
  Future<void> setEnabled(bool enabled) =>
      _save((state.value ?? const CostGate()).copyWith(enabled: enabled));

  /// Sets the daily limit (at least [CostGate.minLimitUsd]).
  Future<void> setLimit(double usd) =>
      _save((state.value ?? const CostGate()).copyWith(dailyLimitUsd: usd));

  Future<void> _save(CostGate gate) async {
    await future.catchError((Object _) => const CostGate());
    await _store.saveGate(gate);
    state = AsyncData(gate);
  }
}

/// The cost gate (off by default).
final aiCostGateProvider =
    AsyncNotifierProvider<AiCostGateNotifier, CostGate>(AiCostGateNotifier.new);

/// Connecting, checking and disconnecting the key.
final aiConnectionServiceProvider = Provider<AiConnectionService>((ref) =>
    AiConnectionService(
        keys: ref.watch(keyStoreProvider),
        provider: ref.watch(aiProviderProvider)));

/// The connection as the settings show it, with the actions that change it. Each action returns
/// the failure to show (usually an [AiFailure] or a [LoginFailure]) or null.
class AiConnectionNotifier extends AsyncNotifier<AiConnectionState> {
  PkceLogin? _login;

  AiConnectionService get _service => ref.read(aiConnectionServiceProvider);

  @override
  Future<AiConnectionState> build() => _service.status();

  /// Checks the stored key again.
  Future<void> refresh() async {
    state = await AsyncValue.guard(_service.status);
  }

  /// Signs in on OpenRouter's page; [callbackPage] is the page the browser shows afterwards.
  Future<Object?> connectByLogin(
      String Function(bool success) callbackPage) async {
    final before = state.value ?? const AiDisconnected();
    final client = ref.read(aiProviderProvider);
    final browser = ref.read(inAppBrowserProvider);
    final login = _login = PkceLogin(
      openBrowser: browser.open,
      closeBrowser: browser.close,
      exchange: client.exchangeCode,
      callbackPage: callbackPage,
    );
    state = const AsyncData(AiWaitingForLogin());
    try {
      state = AsyncData(await _service.connectByLogin(login.run));
      ref
        ..invalidate(aiAccountConnectedProvider)
        ..invalidate(aiNeedsSetUpProvider);
      return null;
    } on Object catch (failure) {
      // Any failure, errors included, ends the waiting state.
      state = AsyncData(before);
      return failure;
    } finally {
      _login = null;
    }
  }

  /// Ends a waiting login.
  void cancelLogin() => _login?.cancel();

  /// Checks and stores a pasted key.
  Future<Object?> pasteKey(String key) async {
    try {
      state = AsyncData(await _service.connectWithKey(key));
      ref
        ..invalidate(aiAccountConnectedProvider)
        ..invalidate(aiNeedsSetUpProvider);
      return null;
    } on Object catch (failure) {
      return failure;
    }
  }

  /// Deletes the key on this device.
  Future<void> disconnect() async {
    await _service.disconnect();
    state = const AsyncData(AiDisconnected());
    ref
      ..invalidate(aiAccountConnectedProvider)
      ..invalidate(aiNeedsSetUpProvider);
  }
}

/// Whether the AI is available on this device: a key is stored for the way requests go (read
/// from the secure storage only, nothing is sent; plan one-tap-story), or that way is the managed
/// one (Kritzel AI), which sets itself up at the first use (plan kritzel-ai-provider). For
/// screens that offer the AI only when it is available ("Find figures" with the AI, the one-tap
/// story); a rejected key still counts (the send then says so). Read again after the settings
/// connect, disconnect or change the way.
final aiAccountConnectedProvider = FutureProvider<bool>((ref) async {
  try {
    if (await ref.watch(keyStoreProvider).read() != null) return true;
    final managed = ref.watch(managedAiAccessProvider);
    return managed != null &&
        await ref.watch(providerSettingsProvider).currentId() ==
            managed.providerId;
  } on Object {
    return false;
  }
});

/// Whether the way requests go is Kritzel AI and it is not set up yet (no key stored): the first
/// AI send will ask a parent to set it up (plan kritzel-ai-provider). Screens that would send by
/// default ("Find figures" with the AI) start with the AI off then, so a scan never opens the set-up
/// unasked. Read again with [aiAccountConnectedProvider].
final aiNeedsSetUpProvider = FutureProvider<bool>((ref) async {
  try {
    final managed = ref.watch(managedAiAccessProvider);
    if (managed == null) return false;
    if (await ref.watch(providerSettingsProvider).currentId() !=
        managed.providerId) {
      return false;
    }
    return await ref.watch(keyStoreProvider).read() == null;
  } on Object {
    return false;
  }
});

/// The connection state of the AI settings (tests override it with a fake notifier).
final aiConnectionProvider =
    AsyncNotifierProvider<AiConnectionNotifier, AiConnectionState>(
        AiConnectionNotifier.new);

/// The parent's current consent (null: not given, withdrawn, or given for an older text or
/// another provider), with the actions that change it.
class AiConsentNotifier extends AsyncNotifier<AiConsent?> {
  ConsentStore get _store => ref.read(consentStoreProvider);

  @override
  Future<AiConsent?> build() =>
      ref.watch(consentStoreProvider).currentConsent();

  /// Stores the consent the parent just agreed to. The state changes once it is written (the
  /// card updates a moment after "Agree", when the device has stored it).
  Future<void> give() async {
    // Safeguard: let a first read that is still running end first, so its result can never
    // replace the new state.
    await future.catchError((Object _) => null);
    state = AsyncData(await _store.give());
  }

  /// Withdraws it: from now on the gateway refuses every request.
  Future<void> withdraw() async {
    await future.catchError((Object _) => null);
    await _store.withdraw();
    state = const AsyncData(null);
  }
}

/// The consent as the settings and `ensureAiConsent` see it.
final aiConsentProvider =
    AsyncNotifierProvider<AiConsentNotifier, AiConsent?>(AiConsentNotifier.new);
