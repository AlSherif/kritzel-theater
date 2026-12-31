// SPDX-License-Identifier: AGPL-3.0-or-later

import 'json_extras.dart';
import 'look_id.dart';
import 'story_script.dart';

/// What a lighting step aims at (format v5): a role on stage, a point of the stage, a light
/// source of the scene's drawing (by its light word and its place among those of that kind, plan
/// glow-tags), a scenery figure (a canvas item, e.g. a sky body), or (format v6) a virtual
/// source ([AmbientSource]: `scene`, `sky`).
sealed class LightTarget {
  const LightTarget({this.extras = JsonExtras.empty});

  /// Unknown keys of this object as read, written back unchanged (ADR-0026).
  final JsonExtras extras;
}

/// A role of the cast.
final class RoleTarget extends LightTarget {
  const RoleTarget(this.role, {super.extras});

  final RoleId role;

  @override
  bool operator ==(Object other) =>
      other is RoleTarget && other.role == role && other.extras == extras;

  @override
  int get hashCode => Object.hash(RoleTarget, role, extras);
}

/// A point of the stage.
final class PointTarget extends LightTarget {
  const PointTarget(this.at, {super.extras});

  final StagePoint at;

  @override
  bool operator ==(Object other) =>
      other is PointTarget && other.at == at && other.extras == extras;

  @override
  int get hashCode => Object.hash(PointTarget, at, extras);
}

/// The light source kinds the stage tells apart, as a [LightSourceTarget] names them: the light
/// words of a figure or drawing (`TagCategory.lightsource`) but `other_light` (plan glow-tags,
/// Decision 1). Named once here (plan effects-round-2, T6; isaqb G3 on the review-fixes plans).
const lightSourceKinds = {
  'sun',
  'moon',
  'star',
  'lamp',
  'candle',
  'fire',
  'window',
  'rainbow',
  'magic',
};

/// The kind every other light word plays as (`other_light` and words outside the list; they
/// glow as other lights and are numbered together).
const otherLightKind = 'otherLight';

/// A light word as a [LightSourceTarget] names its kind: one of [lightSourceKinds] as it is,
/// any other [otherLightKind].
String lightSourceKindOf(String word) => switch (word.trim()) {
      final w when lightSourceKinds.contains(w) => w,
      _ => otherLightKind,
    };

/// The time of day drawn sky bodies suggest (owner, 2026-12-31: "stars and moon are a hint that
/// the time of day is probably night"), from a picture's light words [kinds]: a drawn moon or
/// stars without a sun say `night`; a drawn sun says day, which a scene has anyway, and a
/// picture with both, or with neither, says nothing (null). It is the time of a new scene only
/// when nobody set one: the writer may set any time, and a stored scene keeps its own. The one
/// rule for the writer's scenes and the theater's automatic shows.
LookId? skyTimeHint(Iterable<String> kinds) {
  final words = {for (final k in kinds) lightSourceKindOf(k)};
  final night = words.contains('moon') || words.contains('star');
  return night && !words.contains('sun') ? LookIds.night : null;
}

/// A light source of the scene's drawing: the [index]th one (0 first, in the scan's order) of
/// the light word [kind] (`sun`, `moon`, `star`, `lamp`, `candle`, `fire`, `window`,
/// `otherLight`). One the drawing doesn't have is skipped when the story plays.
final class LightSourceTarget extends LightTarget {
  const LightSourceTarget(this.kind, {this.index = 0, super.extras});

  final LookId kind;
  final int index;

  @override
  bool operator ==(Object other) =>
      other is LightSourceTarget &&
      other.kind == kind &&
      other.index == index &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(LightSourceTarget, kind, index, extras);
}

/// A scenery figure of the scene's canvas (a placed figure that isn't a role, e.g. a sun).
final class FigureTarget extends LightTarget {
  const FigureTarget(this.figure, {super.extras});

  final FigureRef figure;

  @override
  bool operator ==(Object other) =>
      other is FigureTarget && other.figure == figure && other.extras == extras;

  @override
  int get hashCode => Object.hash(FigureTarget, figure, extras);
}

/// A virtual light source (format v6, ADR-0030): `scene` (indirect light on everything, the
/// default source of a light effect) or `sky` (light from above). Open: an id the theater
/// doesn't know plays as `scene`.
final class AmbientSource extends LightTarget {
  const AmbientSource(this.id, {super.extras});

  /// The scene's indirect light.
  static const scene = AmbientSource(LookId('scene'));

  /// Light from the sky above.
  static const sky = AmbientSource(LookId('sky'));

  final LookId id;

  @override
  bool operator ==(Object other) =>
      other is AmbientSource && other.id == id && other.extras == extras;

  @override
  int get hashCode => Object.hash(AmbientSource, id, extras);
}

/// How strong a lighting step is (the effects spike's soft 0.3, normal 0.6, strong 0.9); [off]
/// only for a glow (it puts a light source's glow out).
enum LookStrength { off, soft, normal, strong }

/// A focus's look for the next line: a soft [glow], a [spotlight] (the stage darkens around the
/// target), a [shimmer] (sparkles circling it) or a [pointer] (a small paper arrow).
enum FocusKind { glow, spotlight, shimmer, pointer }

/// The particles of a particles step: [magic] (from a target to a target), [impact] (at a
/// target, toward a direction), [smoke] (at a target) or [custom] ones by a [ParticleSpec].
enum ParticlesKind { magic, impact, smoke, custom }

/// What a lighting end step ends.
enum LightingKind { glow, light, wash, focus, particles }

/// Where a colour wash lies.
enum WashRegion { stage, sky, ground, target }

/// How a colour wash moves.
enum WashMotion { still, drift, pulse, cycle }

/// How a colour wash mixes with the stage: colours toward the wash, light added, or darkened.
enum WashBlend { tint, glow, shade }

/// The shapes of custom particles; a [sprite] is a figure's cut-out ([ParticleSpec.sprite]).
enum ParticleShape { star, dot, scrap, heart, leaf, drop, flake, spark, sprite }

/// Where custom particles come from: the step's `from` target, or a stage edge.
enum ParticleSource { target, edgeTop, edgeLeft, edgeRight, edgeBottom }

/// A colour wash (the looks spike's toolkit): a spectrum of [colours] (ARGB, 2–5) laid along
/// [angleDeg] over [region] (around [target] for [WashRegion.target]), moving by [motion] at
/// [speed] cycles a minute (0–12), mixed by [blend]. A [preset] names a toolkit definition
/// (`wash.sunsetSky`) whose values the theater uses instead of these.
class WashSpec {
  WashSpec({
    this.preset,
    List<int> colours = const [0xFFFFD36B, 0xFFFF9FC8],
    this.region = WashRegion.stage,
    this.target,
    this.motion = WashMotion.still,
    this.blend = WashBlend.tint,
    this.speed = 3,
    this.angleDeg = 0,
    this.extras = JsonExtras.empty,
  }) : colours = List.unmodifiable(colours);

  final LookId? preset;
  final List<int> colours;
  final WashRegion region;
  final LightTarget? target;
  final WashMotion motion;
  final WashBlend blend;
  final double speed;
  final double angleDeg;

  /// Unknown keys of this object as read, written back unchanged (ADR-0026).
  final JsonExtras extras;

  /// The strongest wash of [blend] that still lets the drawing read (the looks spike's lab).
  static double maxStrength(WashBlend blend) => switch (blend) {
        WashBlend.tint => 0.6,
        WashBlend.glow => 0.5,
        WashBlend.shade => 0.45,
      };

  @override
  bool operator ==(Object other) =>
      other is WashSpec &&
      other.preset == preset &&
      _sameInts(other.colours, colours) &&
      other.region == region &&
      other.target == target &&
      other.motion == motion &&
      other.blend == blend &&
      other.speed == speed &&
      other.angleDeg == angleDeg &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(preset, Object.hashAll(colours), region,
      target, motion, blend, speed, angleDeg, extras);
}

/// Custom particles (the looks spike's toolkit): [shape] (or the [sprite] figure's cut-out) in
/// 0–5 [colours] (none: the drawing's), coming from the step's `from` or a stage edge
/// ([source]); [speed] stage units a second (10–900); [directionDeg] (0 right, 90 down; null:
/// toward the step's `to`, else away from the source); [rate] a second (1–60); [reach] stage
/// units (40–2400); [lifetime] seconds (0.4–10; null: from reach and speed); [spread] degrees
/// (0–360); [gravity] (−600–1200; negative: they rise); [size] (10–140, a sprite at most 90);
/// [spin] turns a second (0–8); one [burst] or a stream of [duration] (0.5–60 s; null: 4 s).
/// At once alive: rate × lifetime, at most [maxAlive]. A [preset] names a toolkit definition
/// (`particles.hearts`) whose values the theater uses instead of these.
class ParticleSpec {
  ParticleSpec({
    this.preset,
    this.shape = ParticleShape.star,
    this.sprite,
    List<int> colours = const [],
    this.source = ParticleSource.target,
    this.speed = 160,
    this.directionDeg,
    this.rate = 20,
    this.reach = 400,
    this.lifetime,
    this.spread = 30,
    this.gravity = 0,
    this.size = 36,
    this.spin = 1,
    this.burst = false,
    this.duration,
    this.extras = JsonExtras.empty,
  }) : colours = List.unmodifiable(colours);

  final LookId? preset;
  final ParticleShape shape;
  final FigureRef? sprite;
  final List<int> colours;
  final ParticleSource source;
  final double speed;
  final double? directionDeg;
  final double rate;
  final double reach;
  final double? lifetime;
  final double spread;
  final double gravity;
  final double size;
  final double spin;
  final bool burst;
  final Duration? duration;

  /// Unknown keys of this object as read, written back unchanged (ADR-0026).
  final JsonExtras extras;

  /// The most particles of one effect alive at once (the theater's `ParticleBudget`).
  static const int maxAlive = 150;

  /// Seconds a particle lives: [lifetime], else long enough to fly [reach] at [speed].
  double get life => lifetime ?? reach / (speed > 1 ? speed : 1);

  /// The particles alive at once: [rate] for a burst, else [rate] × [life].
  double get alive => burst ? rate : rate * life;

  @override
  bool operator ==(Object other) =>
      other is ParticleSpec &&
      other.preset == preset &&
      other.shape == shape &&
      other.sprite == sprite &&
      _sameInts(other.colours, colours) &&
      other.source == source &&
      other.speed == speed &&
      other.directionDeg == directionDeg &&
      other.rate == rate &&
      other.reach == reach &&
      other.lifetime == lifetime &&
      other.spread == spread &&
      other.gravity == gravity &&
      other.size == size &&
      other.spin == spin &&
      other.burst == burst &&
      other.duration == duration &&
      other.extras == extras;

  @override
  int get hashCode => Object.hashAll([
        preset,
        shape,
        sprite,
        Object.hashAll(colours),
        source,
        speed,
        directionDeg,
        rate,
        reach,
        lifetime,
        spread,
        gravity,
        size,
        spin,
        burst,
        duration,
        extras,
      ]);
}

bool _sameInts(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
