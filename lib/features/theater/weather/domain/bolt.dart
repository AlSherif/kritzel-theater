// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import '../../effects/effects_model.dart';

// Forked lightning (plan weather-renderers, T1 and T4; docs/evaluations/weather-renderers.md,
// "Findings": the stepped leader branches, the return stroke carries the light, dart leaders
// re-strike the channel without its branches): the bolt's path by midpoint displacement and
// the schedule of its strokes. Pure Dart; `ThunderFlash` bakes and draws them.

/// A point on the stage (stage units).
typedef BoltPoint = ({double x, double y});

/// A bolt: its [channel] from the sky to the ground (65 points) and the [forks] that branch off
/// it (17 points each), every point inside the picture.
final class Bolt {
  const Bolt({required this.channel, this.forks = const []});

  final List<BoltPoint> channel;
  final List<List<BoltPoint>> forks;
}

/// How a bolt is built.
abstract final class BoltRules {
  /// The channel's midpoint-displacement levels (2 points become 65).
  static const int levels = 6;

  /// A fork's levels (17 points).
  static const int forkLevels = 4;

  /// The displacement's factor per level.
  static const double falloff = 0.52;

  /// The channel's first displacement, as a share of the picture's height.
  static const double displacement = 0.138;

  /// A fork's first displacement, as a share of the picture's height.
  static const double forkDisplacement = 0.053;

  /// The chance a joint of the channel grows a fork.
  static const double forkChance = 0.25;

  /// A fork's length, as shares of the picture's height.
  static const double forkMin = 0.12, forkMax = 0.30;
}

/// The bolt of [seed] from [from] (in the sky) to [to] (on the ground band) inside [picture]
/// (left, top, width, height; stage units): six levels of midpoint displacement, the offset
/// × [BoltRules.falloff] per level; at each joint (not the first six or the last eight) a fork
/// with [BoltRules.forkChance], up to [forks], each 12 to 30 % of the picture's height long and
/// built the same way with four levels. Every point is held inside the picture.
Bolt buildBolt(
  int seed,
  BoltPoint from,
  BoltPoint to, {
  required ({double left, double top, double width, double height}) picture,
  int forks = 0,
}) {
  final random = math.Random(seed);
  final h = picture.height;
  BoltPoint inside(BoltPoint p) => (
        x: p.x.clamp(picture.left, picture.left + picture.width).toDouble(),
        y: p.y.clamp(picture.top, picture.top + h).toDouble(),
      );
  List<BoltPoint> grow(BoltPoint a, BoltPoint b, double disp, int depth) {
    var points = [a, b];
    for (var d = 0; d < depth; d++) {
      final out = <BoltPoint>[points.first];
      for (var i = 1; i < points.length; i++) {
        final p = points[i - 1], q = points[i];
        final nx = -(q.y - p.y), ny = q.x - p.x;
        final len = math.max(1e-6, math.sqrt(nx * nx + ny * ny));
        final off = (random.nextDouble() * 2 - 1) * disp;
        out
          ..add((
            x: (p.x + q.x) / 2 + nx / len * off,
            y: (p.y + q.y) / 2 + ny / len * off
          ))
          ..add(q);
      }
      points = out;
      disp *= BoltRules.falloff;
    }
    return [for (final p in points) inside(p)];
  }

  final channel = grow(
      inside(from), inside(to), BoltRules.displacement * h, BoltRules.levels);
  final branches = <List<BoltPoint>>[];
  for (var i = 6; i < channel.length - 8 && branches.length < forks; i++) {
    if (random.nextDouble() >= BoltRules.forkChance) continue;
    final p = channel[i];
    final side = random.nextBool() ? -1.0 : 1.0;
    final len = h *
        (BoltRules.forkMin +
            random.nextDouble() * (BoltRules.forkMax - BoltRules.forkMin));
    final end = (
      x: p.x + side * len * (0.5 + random.nextDouble() * 0.6),
      y: p.y + len,
    );
    branches.add(
        grow(p, end, BoltRules.forkDisplacement * h, BoltRules.forkLevels));
    // Forks stand apart along the channel.
    i += 3;
  }
  return Bolt(channel: channel, forks: branches);
}

/// One stroke of a lightning: it starts [at] seconds into the flash, lights the channel for
/// [seconds] at [brightness] (0..1), with its forks ([forks]: only the first, the stepped
/// leader's return stroke).
typedef BoltStroke = ({
  double at,
  double brightness,
  bool forks,
  double seconds
});

/// The strokes of a lightning (plan weather-renderers, Decision 4): the return stroke with its
/// forks, then up to two dimmer re-strikes of the channel alone (dart leaders) 150 and 240 ms
/// later: at most three, so never more than three flashes in a second while bolts stand at
/// least [ThunderRules.boltGapSeconds] apart. [flashes] 1–2 gives one re-strike for 2;
/// [extra] (0..1, a seeded draw) adds the second when it is under 0.6 and [flashes] is 2.
/// Under [reduceMotion] one soft, slow flash without forks.
List<BoltStroke> strokesOf(
  LightStrength strength, {
  int flashes = 2,
  double extra = 1,
  bool reduceMotion = false,
}) {
  if (reduceMotion) {
    return const [(at: 0, brightness: 0.5, forks: false, seconds: 0.5)];
  }
  final s = 0.75 + 0.25 * strength.value;
  return [
    (at: 0, brightness: s, forks: true, seconds: 0.09),
    if (flashes >= 2)
      (at: 0.15, brightness: 0.7 * s, forks: false, seconds: 0.06),
    if (flashes >= 2 && extra < 0.6)
      (at: 0.24, brightness: 0.5 * s, forks: false, seconds: 0.05),
  ];
}

/// How bright a lightning's channel is [t] seconds in (the brightest stroke lit then), and
/// whether its forks show.
({double channel, bool forks}) boltAt(List<BoltStroke> strokes, double t) {
  var channel = 0.0;
  var forks = false;
  for (final s in strokes) {
    final d = t - s.at;
    if (d >= 0 && d < s.seconds) {
      channel = math.max(channel, s.brightness);
      forks = forks || s.forks;
    }
  }
  return (channel: channel, forks: forks);
}

/// The stage's flash (0..1) [t] seconds into a lightning: each stroke flashes at its
/// brightness and decays over [ThunderRules.flashDecaySeconds] (half a second under
/// [reduceMotion]); the brightest wins.
double boltFlashAt(List<BoltStroke> strokes, double t,
    {bool reduceMotion = false}) {
  final decay = reduceMotion ? 0.5 : ThunderRules.flashDecaySeconds;
  var flash = 0.0;
  for (final s in strokes) {
    final d = t - s.at;
    if (d < 0) continue;
    final rise = reduceMotion ? math.min(1.0, d / 0.25) : 1.0;
    flash = math.max(flash, s.brightness * rise * math.exp(-d / decay));
  }
  return flash;
}

/// How many separate flashes the schedule [strokes] gives inside any one second (a flash is a
/// stroke; a test helper for WCAG 2.3.1).
int flashesPerSecond(List<BoltStroke> strokes) {
  var most = 0;
  for (final a in strokes) {
    final n = strokes.where((b) => b.at >= a.at && b.at < a.at + 1).length;
    most = math.max(most, n);
  }
  return most;
}
