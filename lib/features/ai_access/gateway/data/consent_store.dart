// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/ai_ports.dart';
import '../domain/consent.dart';

/// The parent's consent on this device (ADR-0016 items 4 and 5) in `shared_preferences`: the
/// version, the date and the provider it was given for (keys `ai_access.consent.*`). Read anew on
/// every check, so a withdrawal counts at once; a store that can't be read counts as no consent.
/// The provider is its definition's id; a consent stored for OpenRouter's base URL (before plan
/// provider-port) counts for `openrouter-own` and is rewritten with the id when read.
final class ConsentStore implements ConsentCheck {
  /// The consent for the fixed provider id [provider].
  ConsentStore({
    required String provider,
    Future<SharedPreferences> Function()? store,
    DateTime Function()? now,
  }) : this.of(() async => provider, store: store, now: now);

  /// The consent for the provider [provider] names when asked (the chosen definition's id).
  ConsentStore.of(
    Future<String> Function() provider, {
    Future<SharedPreferences> Function()? store,
    DateTime Function()? now,
  })  : _providerId = provider,
        _store = store ?? SharedPreferences.getInstance,
        _now = now ?? DateTime.now;

  final Future<String> Function() _providerId;
  final Future<SharedPreferences> Function() _store;
  final DateTime Function() _now;

  static const _version = 'ai_access.consent.version';
  static const _givenAt = 'ai_access.consent.givenAt';
  static const _provider = 'ai_access.consent.provider';

  /// The stored consent, if it is current for the provider requests go to now; null otherwise.
  Future<AiConsent?> currentConsent() async {
    try {
      final current = await _providerId();
      final store = await _store();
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
      return consent.isCurrentFor(current) ? consent : null;
    } on Object {
      return null;
    }
  }

  @override
  Future<bool> hasCurrentConsent() async => await currentConsent() != null;

  /// Stores today's consent for the provider requests go to now and returns it.
  Future<AiConsent> give() async {
    final consent = AiConsent(
        version: consentVersion,
        givenAt: _now(),
        provider: await _providerId());
    final store = await _store();
    await store.setInt(_version, consent.version);
    await store.setString(_givenAt, consent.givenAt.toUtc().toIso8601String());
    await store.setString(_provider, consent.provider);
    return consent;
  }

  /// Withdraws the consent: from now on nothing is sent (the key stays).
  Future<void> withdraw() async {
    final store = await _store();
    // The version first: without it no consent counts, even if a later removal fails.
    await store.remove(_version);
    await store.remove(_givenAt);
    await store.remove(_provider);
  }
}
