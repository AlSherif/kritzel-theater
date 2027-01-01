// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../effects/effects_model.dart' show SkyClaim;

/// Which light a step added says what the sky shows (owner, 2026-12-31: sunshine shows the sun
/// and hides the moon and the stars, a night light the other way round): each light effect
/// claims the sky under its key until it ends, and the claim made last counts. Pure Dart.
final class SkyClaims {
  final _claims = <String, ({SkyClaim claim, bool whileStars})>{};

  /// The light effect [key] claims the sky until [end]. With [whileStars] (the stars' effect)
  /// it counts only while the time shows stars.
  void add(String key, SkyClaim claim, {bool whileStars = false}) => _claims
    ..remove(key)
    ..[key] = (claim: claim, whileStars: whileStars);

  /// Ends the claim of [key]; whether there was one.
  bool end(String key) => _claims.remove(key) != null;

  void clear() => _claims.clear();

  /// The claim that counts now: the one made last, leaving out the stars' while the time shows
  /// no stars ([starsShow]; `light:star` shows none by day, so it takes no sun away either).
  SkyClaim? now({required bool starsShow}) {
    SkyClaim? last;
    for (final c in _claims.values) {
      if (!c.whileStars || starsShow) last = c.claim;
    }
    return last;
  }
}
