// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/ai_ports.dart';
import '../domain/ai_provider_definition.dart' show openRouterOwnId;
import '../domain/consent.dart';

/// The parent's consent on this device (ADR-0016 items 4 and 5) in `shared_preferences`: the
/// version, the date and the provider it was given for (keys `ai_access.consent.*`). Read anew on
/// every check, so a withdrawal counts at once; a store that can't be read counts as no consent.
/// The provider is its definition's id; a consent stored for OpenRouter's base URL (before plan
/// provider-port) counts for `openrouter-own` and is rewritten with the id when read.
/// Each provider keeps its own consent (plan kritzel-ai-provider): the own account in the keys
/// above, any other provider in `ai_access.consent.<id>.*`, so choosing the other way and back
/// doesn't ask again; its text's version comes from [versionOf].
final class ConsentStore implements ConsentCheck {
  /// The consent for the fixed provider id [provider].
  ConsentStore({
    required String provider,
    Future<SharedPreferences> Function()? store,
    DateTime Function()? now,
    int Function(String provider)? versionOf,
  }) : this.of(() async => provider,
            store: store, now: now, versionOf: versionOf);

  /// The consent for the provider [provider] names when asked (the chosen definition's id).
  ConsentStore.of(
    Future<String> Function() provider, {
    Future<SharedPreferences> Function()? store,
    DateTime Function()? now,
    int Function(String provider)? versionOf,
  })  : _providerId = provider,
        _store = store ?? SharedPreferences.getInstance,
        _now = now ?? DateTime.now,
        _versionOf = versionOf ?? _ownVersion;

  final Future<String> Function() _providerId;
  final Future<SharedPreferences> Function() _store;
  final DateTime Function() _now;
  final int Function(String provider) _versionOf;

  static int _ownVersion(String _) => consentVersion;

  static const _version = 'ai_access.consent.version';
  static const _givenAt = 'ai_access.consent.givenAt';
  static const _provider = 'ai_access.consent.provider';

  /// The keys of [provider]'s own record (any provider but the own account).
  static String _keyOf(String provider, String field) =>
      'ai_access.consent.$provider.$field';

  /// The stored consent, if it is current for the provider requests go to now; null otherwise.
  Future<AiConsent?> currentConsent() async {
    try {
      final current = await _providerId();
      final store = await _store();
      final currentVersion = _versionOf(current);
      if (current != openRouterOwnId) {
        final version = store.getInt(_keyOf(current, 'version'));
        final givenAt = DateTime.tryParse(
            store.getString(_keyOf(current, 'givenAt')) ?? '');
        if (version == null || givenAt == null) return null;
        final consent =
            AiConsent(version: version, givenAt: givenAt, provider: current);
        return consent.isCurrentFor(current, currentVersion: currentVersion)
            ? consent
            : null;
      }
      final version = store.getInt(_version);
      final givenAt = DateTime.tryParse(store.getString(_givenAt) ?? '');
      final stored = store.getString(_provider);
      if (version == null || givenAt == null || stored == null) return null;
      final provider = consentProviderId(stored);
      if (provider != stored) {
        // The migration: the base URL becomes the provider's id (a failed write changes
        // nothing: the next read maps it again).
        try {
          await store.setString(_provider, provider);
        } on Object {
          // Read as mapped all the same.
        }
      }
      final consent =
          AiConsent(version: version, givenAt: givenAt, provider: provider);
      return consent.isCurrentFor(current, currentVersion: currentVersion)
          ? consent
          : null;
    } on Object {
      return null;
    }
  }

  @override
  Future<bool> hasCurrentConsent() async => await currentConsent() != null;

  /// Stores today's consent for the provider requests go to now and returns it.
  Future<AiConsent> give() async {
    final provider = await _providerId();
    final consent = AiConsent(
        version: _versionOf(provider), givenAt: _now(), provider: provider);
    final store = await _store();
    if (provider != openRouterOwnId) {
      await store.setInt(_keyOf(provider, 'version'), consent.version);
      await store.setString(_keyOf(provider, 'givenAt'),
          consent.givenAt.toUtc().toIso8601String());
      return consent;
    }
    await store.setInt(_version, consent.version);
    await store.setString(_givenAt, consent.givenAt.toUtc().toIso8601String());
    await store.setString(_provider, consent.provider);
    return consent;
  }

  /// Withdraws the consent: from now on nothing is sent (the key stays).
  Future<void> withdraw() async {
    final provider = await _providerId();
    final store = await _store();
    if (provider != openRouterOwnId) {
      await store.remove(_keyOf(provider, 'version'));
      await store.remove(_keyOf(provider, 'givenAt'));
      return;
    }
    // The version first: without it no consent counts, even if a later removal fails.
    await store.remove(_version);
    await store.remove(_givenAt);
    await store.remove(_provider);
  }
}
