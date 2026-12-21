// SPDX-License-Identifier: AGPL-3.0-or-later

import 'light_rules.dart';
import 'look_grade.dart';

// The seasons and the mood looks of the looks spike (plan looks-spike, items 3–5): each a grade
// of the whole scene plus its tweaks to the effects. The values come from the draft definitions
// (`seasons.json`, `moods.json`); the type and the rule of how a scene's looks stack stay code.

/// What a season or a mood look does to a scene: its [grade] (combined with the time's and the
/// weather's, [LookGrade.combine]); its [glow] scaling of every light source; a factor on every
/// particle effect's amount ([particles]); the transitions' [pace] (null: the time's or the
/// story's); [variants]: the effect variant ids it picks per renderer (`lightning` →
/// `lightning.diagonal`, `clouds` → `clouds.storm` …; a renderer not named keeps its default);
/// [nightDarken] 0..0.3 extra darkness of its nights.
final class LookStyle {
  const LookStyle({
    this.grade = LookGrade.neutral,
    this.glow = GlowScale.none,
    this.particles = 1,
    this.pace,
    this.variants = const {},
    this.nightDarken = 0,
  });

  static const LookStyle none = LookStyle();

  final LookGrade grade;
  final GlowScale glow;
  final double particles;
  final TransitionPace? pace;
  final Map<String, String> variants;
  final double nightDarken;
}

/// The variant a scene plays for [renderer]: the writer's own pick ([chosen]) first, then the
/// mood look's, then the season's, then the weather's, else [fallback] (the renderer's
/// default variant). A pick for another renderer (a `clouds.*` id for `lightning`) is ignored.
String variantFor(
  String renderer, {
  String? chosen,
  LookStyle mood = LookStyle.none,
  LookStyle season = LookStyle.none,
  Map<String, String> weather = const {},
  required String fallback,
}) {
  bool fits(String? id) => id != null && id.startsWith('$renderer.');
  if (fits(chosen)) return chosen!;
  for (final id in [
    mood.variants[renderer],
    season.variants[renderer],
    weather[renderer]
  ]) {
    if (fits(id)) return id!;
  }
  return fallback;
}

/// The glow of a light source under a scene's looks: [look]'s strength and reach scaled, its
/// light pulled into the centre by [GlowScale.core] (the core grows, the reach shrinks), its
/// colour's saturation scaled, the sun's rays kept only while [GlowScale.rays] is above a half.
GlowLook scaledGlow(GlowLook look, GlowScale scale) {
  final core = look.core + (0.95 - look.core) * scale.core.clamp(0.0, 1.0);
  return GlowLook(
    kind: look.kind,
    colour: saturateArgb(look.colour, scale.colour.clamp(0.0, 2.0)),
    reach: look.reach * scale.reach.clamp(0.05, 3.0),
    core: core,
    strength: (look.strength * scale.strength).clamp(0.0, 1.0),
    twinkleHz: look.twinkleHz * scale.twinkle.clamp(0.0, 3.0),
    flickerHz: (look.flickerHz * scale.twinkle.clamp(0.0, 3.0)).clamp(0.0, 1.0),
    rays: look.rays && scale.rays > 0.5,
    rayCount: look.rayCount,
    droop: look.droop,
  );
}
