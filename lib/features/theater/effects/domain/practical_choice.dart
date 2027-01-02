// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'light_rig.dart';
import 'light_share.dart';

// The practical lights of a scene (plan light-sources-and-shapes, Decision 3; ADR-0036): the
// grade's pass draws at most [LightRig.maxPracticals] of them; when more ask, the strongest by
// share × area keep lighting and the rest keep only their halo, named for the probe and the
// developer overlay (nothing dropped silently, ADR-0026). And how much light a place gets from
// them, for the figures' contour glow in the dark. Pure Dart.

/// One light that asks to be a practical: its [name] (`lightsource:lamp#0`, `effect:light`,
/// `lightOn`, …) and its [practical] in the stage's fractions (x, y of the stage; rx, ry
/// shares of the stage height).
typedef PracticalCandidate = ({String name, Practical practical});

/// The practicals of [candidates] the pass draws: at most [max], the strongest by the light they
/// give their area ([practicalShare] over it, under the rig's [falloff]) first, ties in the
/// order given; [haloOnly] names the rest.
({List<PracticalCandidate> lit, List<String> haloOnly}) choosePracticals(
    List<PracticalCandidate> candidates,
    {int max = LightRig.maxPracticals,
    double falloff = 0}) {
  double weight(PracticalCandidate c) {
    // The share over the area, by eight rings.
    final p = c.practical;
    var sum = 0.0;
    for (var i = 0; i < 8; i++) {
      final r = (i + 0.5) / 8;
      sum += practicalShare(p, r, falloff: falloff) * r;
    }
    return sum * p.rx * p.ry;
  }

  final order = [
    for (var i = 0; i < candidates.length; i++)
      if (candidates[i].practical.strength > 0.001) i
  ]..sort((a, b) {
      final byWeight = weight(candidates[b]).compareTo(weight(candidates[a]));
      return byWeight != 0 ? byWeight : a.compareTo(b);
    });
  final lit = [for (final i in order.take(max)) candidates[i]];
  return (
    lit: lit,
    haloOnly: [for (final i in order.skip(max)) candidates[i].name],
  );
}

/// What a fire's practical is called: `fire:` and its key.
const String firePracticalPrefix = 'fire:';

/// Whether [p] is a point practical (a glow, a pool, a patch, a drawn light): its falloff starts
/// before 0.5. Spots (a torch, `lightOn`, a beam: 0.5 and more) keep their size and edge in the
/// dark.
bool isPointPractical(Practical p) => p.inner < 0.5 || p.inner >= 0.8;

/// The share of the dark the practical [p] takes at [r] of its radius (0 at the light, 1 at its
/// edge), as the shader's `shareOf` has it: a point light's [pointShare]; for a spot and a patch
/// the strength times the smoothstep from its inner edge; and under a [falloff] above 0 (in the
/// dark) for every point practical ([isPointPractical]) the strength times [darkFade].
double practicalShare(Practical p, double r, {double falloff = 0}) {
  if (p.strength <= 0 || r >= 1) return 0;
  if (falloff > 0 && isPointPractical(p)) {
    return p.strength * darkFade(r, falloff);
  }
  return falloff <= 0 && p.inner < 0.5
      ? pointShare(r, p.strength)
      : p.strength * (1 - _smoothstep(p.inner, 1, r));
}

/// How much a practical [p] lights the place [x], [y] (the stage's fractions) on a stage of
/// [aspect] (width ÷ height): its [practicalShare] there.
double practicalLevelAt(Practical p, double x, double y,
    {double falloff = 0, double aspect = 16 / 9}) {
  if (p.strength <= 0 || p.rx <= 0 || p.ry <= 0) return 0;
  final dx = (x - p.x) * aspect / p.rx, dy = (y - p.y) / p.ry;
  return practicalShare(p, math.sqrt(dx * dx + dy * dy), falloff: falloff);
}

/// The light the [practicals] and a [flash] (0..1) give the place [x], [y]: how much of the dark
/// they take together, as the shader has it (each its share of what the others leave; 0..1).
double lightLevelAt(List<Practical> practicals, double x, double y,
    {double falloff = 0, double aspect = 16 / 9, double flash = 0}) {
  var left = 1 - flash.clamp(0.0, 1.0);
  for (final p in practicals) {
    left *= 1 - practicalLevelAt(p, x, y, falloff: falloff, aspect: aspect);
  }
  return 1 - left;
}

/// The contour glow a figure keeps where light falls on it (plan light-sources-and-shapes,
/// Decision 14): [glow] (the time's `contourGlow`, or `speakerGlow` for the figure that speaks)
/// times `1 − min(1, light ÷ 0.4)`: all of it in the dark, none from a light level of 0.4 on.
double contourGlowOf(double glow, double light) =>
    glow * (1 - math.min(1.0, math.max(0.0, light) / 0.4));

double _smoothstep(double a, double b, double x) {
  if (b <= a) return x < a ? 0 : 1;
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}
