// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'light_rig.dart';

// The practical lights of a scene (plan light-sources-and-shapes, Decision 3; ADR-0036): the
// grade's pass draws at most [LightRig.maxPracticals] of them; when more ask, the strongest by
// strength × area keep lighting and the rest keep only their halo, named for the probe and the
// developer overlay (nothing dropped silently, ADR-0026). And how much light a place gets from
// them, for the figures' contour glow in the dark. Pure Dart.

/// One light that asks to be a practical: its [name] (`lightsource:lamp#0`, `effect:light`,
/// `lightOn`, …) and its [practical] in the stage's fractions (x, y of the stage; rx, ry
/// shares of the stage height).
typedef PracticalCandidate = ({String name, Practical practical});

/// The practicals of [candidates] the pass draws: at most [max], the strongest by strength ×
/// area (rx × ry) first, ties in the order given; [haloOnly] names the rest.
({List<PracticalCandidate> lit, List<String> haloOnly}) choosePracticals(
    List<PracticalCandidate> candidates,
    {int max = LightRig.maxPracticals}) {
  double weight(PracticalCandidate c) =>
      c.practical.strength * c.practical.rx * c.practical.ry;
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

/// [lit] with the fires sharing their light where others already shine (plan effect-looks, T5):
/// the grade adds the practicals up, so two fires beside each other, or a fire at a lamp, would
/// burn the picture out to white. Each fire keeps `1 ÷ (1 + the others' level at its place)` of
/// its strength: a lone fire all of it, and any number of fires at one place together at most
/// 1. Every other light stays as it is.
List<PracticalCandidate> shareFireLight(List<PracticalCandidate> lit,
    {double falloff = 0}) {
  bool isFire(PracticalCandidate c) => c.name.startsWith(firePracticalPrefix);
  if (lit.length < 2 || !lit.any(isFire)) return lit;
  return [
    for (final c in lit)
      if (!isFire(c))
        c
      else
        (
          name: c.name,
          practical: Practical(
            x: c.practical.x,
            y: c.practical.y,
            rx: c.practical.rx,
            ry: c.practical.ry,
            colour: c.practical.colour,
            inner: c.practical.inner,
            strength: c.practical.strength /
                (1 +
                    lightLevelAt([
                      for (final o in lit)
                        if (!identical(o, c) && o.name != c.name) o.practical,
                    ], c.practical.x, c.practical.y, falloff: falloff)),
          ),
        ),
  ];
}

/// Whether [p] is a point practical (a glow, a pool, a patch, a drawn light): its falloff starts
/// before 0.5. Spots (a torch, `lightOn`, a beam: 0.5 and more) keep their size and edge in the
/// dark.
bool isPointPractical(Practical p) => p.inner < 0.5 || p.inner >= 0.8;

/// How much a practical [p] lights the place [x], [y] (the stage's fractions) on a stage of
/// [aspect] (width ÷ height): its strength times its edge (the shader's smoothstep from its
/// inner edge) or, for a point practical under a [falloff] above 0, [darkFade].
double practicalLevelAt(Practical p, double x, double y,
    {double falloff = 0, double aspect = 16 / 9}) {
  if (p.strength <= 0 || p.rx <= 0 || p.ry <= 0) return 0;
  final dx = (x - p.x) * aspect / p.rx, dy = (y - p.y) / p.ry;
  final r = math.sqrt(dx * dx + dy * dy);
  if (r >= 1) return 0;
  final edge = falloff > 0 && isPointPractical(p)
      ? darkFade(r, falloff)
      : 1 - _smoothstep(p.inner, 1, r);
  return p.strength * edge;
}

/// The light the [practicals] and a [flash] (0..1) give the place [x], [y]: their summed level.
double lightLevelAt(List<Practical> practicals, double x, double y,
    {double falloff = 0, double aspect = 16 / 9, double flash = 0}) {
  var sum = flash;
  for (final p in practicals) {
    sum += practicalLevelAt(p, x, y, falloff: falloff, aspect: aspect);
  }
  return sum;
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
