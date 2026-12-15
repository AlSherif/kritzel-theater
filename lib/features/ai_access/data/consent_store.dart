// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/ai_ports.dart';
import '../domain/consent.dart';

/// The parent's consent on this device (ADR-0016 items 4 and 5) in `shared_preferences`: the
/// version, the date and the provider it was given for (keys `ai_access.consent.*`). Read anew on
/// every check, so a withdrawal counts at once; a store that can't be read counts as no consent.
final class ConsentStore implements ConsentCheck {
  ConsentStore({
    required this.provider,
    Future<SharedPreferences> Function()? store,
    DateTime Function()? now,
  })  : _store = store ?? SharedPreferences.getInstance,
        _now = now ?? DateTime.now;

  /// The provider requests go to now (its base URL).
  final String provider;
  final Future<SharedPreferences> Function() _store;
  final DateTime Function() _now;

  static const _version = 'ai_access.consent.version';
  static const _givenAt = 'ai_access.consent.givenAt';
  static const _provider = 'ai_access.consent.provider';

  /// The stored consent, if it is current for [provider]; null otherwise.
  Future<AiConsent?> currentConsent() async {
    try {
      final store = await _store();
      final version = store.getInt(_version);
      final givenAt = DateTime.tryParse(store.getString(_givenAt) ?? '');
      final provider = store.getString(_provider);
      if (version == null || givenAt == null || provider == null) return null;
      final consent =
          AiConsent(version: version, givenAt: givenAt, provider: provider);
      return consent.isCurrentFor(this.provider) ? consent : null;
    } on Object {
      return null;
    }
  }

  @override
  Future<bool> hasCurrentConsent() async => await currentConsent() != null;

  /// Stores today's consent for [provider] and returns it.
  Future<AiConsent> give() async {
    final consent =
        AiConsent(version: consentVersion, givenAt: _now(), provider: provider);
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
