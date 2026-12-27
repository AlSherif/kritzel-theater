// SPDX-License-Identifier: AGPL-3.0-or-later

/// Who a story was written for (format v5; owner, 2026-12-21: "All stories must be marked with
/// their intended audience"): the AI rules it was written under, not what the stage plays. An
/// open id like a system mark (ADR-0026): [little], [child], [teen] and [adult] are known
/// (ADR-0039: one per look); a well-formed unknown one is kept and stored, a malformed one is
/// rejected when read.
///
/// Every story before the audience setting was written under the child rules, so the v4 → v5
/// migration and code-built stories use [child]. The setting, the writers' stamp and its uses
/// come with the batch "Easy AI access & content safety" (its plan audience-setting); `stories`
/// never imports `ai_access`'s audience, the writing part maps it.
extension type const StoryAudience(String id) {
  static const little = StoryAudience('little');
  static const child = StoryAudience('child');
  static const teen = StoryAudience('teen');
  static const adult = StoryAudience('adult');

  /// The audiences this version knows, from the youngest to the oldest.
  static const known = [little, child, teen, adult];

  static final _pattern = RegExp(r'^[a-z][a-z0-9-]{0,31}$');

  /// Whether [id] has the form of an audience.
  static bool isWellFormed(String id) => _pattern.hasMatch(id);

  /// Whether this version knows this audience.
  bool get isKnown => known.contains(this);
}
