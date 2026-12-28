// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

import '../../safety/safety.dart';

/// The parent's audience setting in `shared_preferences` (plan audience-setting):
/// `ai_access.audience` (the audience's id: `little`, `child`, `teen`, `adult`; unset: `child`) and `ai_access.audience.extraRules`
/// (the parent's extra rules; unset or empty: none). Nothing about the requests themselves.
final class AudiencePrefs implements AudienceSetting {
  AudiencePrefs({Future<SharedPreferences> Function()? store})
      : _store = store ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _store;

  static const _audience = 'ai_access.audience';
  static const _extraRules = 'ai_access.audience.extraRules';

  @override
  Future<AudienceRules> rules() async {
    try {
      final store = await _store();
      return AudienceRules(AiAudience(store.getString(_audience) ?? 'child'),
          extraRules: store.getString(_extraRules));
    } on Object {
      // The rules for kids, marked as not read (the stage plays soft for a show without a story).
      return AudienceRules.unread;
    }
  }

  /// Stores [audience]; the default (`child`) removes the entry.
  Future<void> saveAudience(AiAudience audience) async {
    final store = await _store();
    if (audience == AiAudience.child) {
      await store.remove(_audience);
    } else {
      await store.setString(_audience, audience.id);
    }
  }

  /// Stores the extra rules as typed (at most [AudienceRules.maxExtraRulesLength] code points
  /// kept); an empty text removes them.
  Future<void> saveExtraRules(String text) async {
    final store = await _store();
    final runes = text.runes;
    final kept = runes.length <= AudienceRules.maxExtraRulesLength
        ? text
        : String.fromCharCodes(runes.take(AudienceRules.maxExtraRulesLength));
    if (kept.trim().isEmpty) {
      await store.remove(_extraRules);
    } else {
      await store.setString(_extraRules, kept);
    }
  }
}
