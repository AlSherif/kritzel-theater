// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

// The cast shadows of the figures (plan shadows, Decision 3; ADR-0030 amendment "Shadows"): which
// light casts a figure's shadow and how it lies, on two levels (the owner, 2026-12-24): a real
// shadow from a real light that lights the scene (the rig's key: the sun or the moon on its arc,
// plan light-rig; a beam, a light with a placed source, a drawn lamp keeping a pool in the
// dark), a mild soft one under the feet from a key too faint to cast (or a visible sun on a stage
// without a rig), none otherwise.
// Pure Dart in stage units (1600 × 900, y down); the stage gathers the inputs and draws.

/// What kind of light a [CastLight] is.
enum CastLightKind {
  /// A light at a place (a light effect with a placed source, a drawn lamp, candle, fire or
  /// window keeping a pool in the dark): its falloff counts.
  point,

  /// A beam from its origin onto what it aims at (a light step, a light effect `shape:beam`).
  beam,

  /// The rig's key (plan light-rig, T5; in place of the low sun, the moonlight and the mild
  /// level's sun): the sun or the moon on its [CastLight.arc], the whole stage. At or above
  /// [ShadowTuning.minEffective] a real shadow by the arc, below it the mild one under the feet.
  key,
}

/// A light that may cast shadows: its [kind], where it shines from ([x], [y]; NaN for a key
/// without a known place), its [strength] (0..1; a key's: what it shines with, times the
/// weather's factor), how far it lights ([reach], point and beam; null: the whole stage), whose
/// light it is ([owner]: the role carrying it, a source key; that role casts no shadow from it),
/// for a beam the ellipse it lights ([lit]: the figures inside it cast), and for a key its
/// [arc] (degrees: 0 the left horizon, 90 overhead, 180 the right horizon; NaN for the others) and
/// how far it is there ([shown], 0..1: the shadow of a drawn moon that comes or hides comes and
/// goes with it) and how far it is a drawn moon's gentle light ([gentle], 0..1: its shadow leans and
/// reaches further than the sun's at the same place, [moonShadowShape]).
typedef CastLight = ({
  CastLightKind kind,
  double x,
  double y,
  double strength,
  double? reach,
  String? owner,
  ({double x, double y, double rx, double ry})? lit,
  double arc,
  double shown,
  double gentle,
});

/// A [CastLight] with the optional parts left out.
CastLight castLight(CastLightKind kind,
        {double x = double.nan,
        double y = double.nan,
        double strength = 1,
        double? reach,
        String? owner,
        ({double x, double y, double rx, double ry})? lit,
        double arc = double.nan,
        double shown = 1,
        double gentle = 0}) =>
    (
      kind: kind,
      x: x,
      y: y,
      strength: strength,
      reach: reach,
      owner: owner,
      lit: lit,
      arc: arc,
      shown: shown,
      gentle: gentle,
    );

/// How a figure is drawn, for its shadow: from the [side], from the [front], or from above
/// ([top]: an offset drop shadow instead of one on the ground).
enum CasterView { side, front, top }

/// A figure that may cast a shadow: its [role], its foot point ([footX], [footY]: the bottom
/// centre on the foot line), its size, how far it is lifted above the foot line ([lift]), its
/// [view], and whether it never casts one ([castsNone]: a sky body, a glowing light figure).
typedef ShadowCaster = ({
  String role,
  double footX,
  double footY,
  double width,
  double height,
  double lift,
  CasterView view,
  bool castsNone,
});

/// How a figure's shadow is decided: by the lights ([auto]), forced by `shadow:cast`
/// ([forced]), or switched off by `shadow:none` ([none]).
enum ShadowMode { auto, forced, none }

/// How long a forced shadow lies (`shadow:cast`'s `length`).
enum ShadowLength { short, normal, long }

/// How a figure's shadow lies: the index of the [light] in the list that casts it (-1: a
/// contact shadow without a light, or a forced one from a light outside the list), the [shear] (x per y on the stage, ±2.5), the [squash] (its
/// height as a share of the figure's), its [alpha], its [blur] (stage units), an offset
/// ([dx], [dy]: a top view's drop shadow, the mild shadow's nudge away from the sun), how much
/// wider it lies ([widen]: a lifted figure's), and whether it is the [mild] one.
typedef CastShadow = ({
  int light,
  double shear,
  double squash,
  double alpha,
  double blur,
  double dx,
  double dy,
  double widen,
  bool mild,
});

/// The numbers of the rule, in one place so the owner's device check can tune them.
abstract final class ShadowTuning {
  /// Below this effective strength (strength × falloff) a light casts no real shadow.
  static const double minEffective = 0.15;

  /// The shear's limit (x per y).
  static const double maxShear = 2.5;

  /// The least height difference the shear divides by (stage units).
  static const double minDrop = 60;

  /// The squash by length (clamped to [maxSquash]; a key's goes by its arc, from
  /// [contactSquash] overhead to [maxSquash] at the horizon).
  static const double squashShort = 0.2;
  static const double squashNormal = 0.35;
  static const double squashLong = 0.55;
  static const double maxSquash = 0.6;

  /// The least sine of a key's arc the shear divides by (plan light-rig: `cos(arc) ÷
  /// max(sin(arc), 0.16)`, a sun at the horizon still leaves a finite shadow).
  static const double minKeySine = 0.16;

  /// A key's real shadow's alpha: a base and a share per effective strength (capped at
  /// [maxAlpha]); a whole-stage light is fainter than a lamp's, so the noon sun's short shadow
  /// reads as today's mild one.
  static const double keyAlphaBase = 0.15;
  static const double keyAlphaPerStrength = 0.3;

  /// A drawn moon's shadow in a time without a key (owner, 2027-01-02: the moon is to be seen as
  /// the source of the shadow): how much further it leans than the arc says, its squash under a
  /// moon overhead, and the shear from which it is as long as a lamp's ([squashNormal]).
  static const double moonLean = 3.2;
  static const double moonSquashLeast = 0.16;
  static const double moonLongShear = 1.4;

  /// A real shadow's alpha per effective strength, and its cap.
  static const double alphaPerStrength = 0.45;
  static const double maxAlpha = 0.5;

  /// The blur as a share of the figure's height (soft, hard edge).
  static const double blurSoft = 0.03;
  static const double blurHard = 0.01;

  /// A top view's drop shadow offset as a share of its size.
  static const double topOffset = 0.04;

  /// The lift (share of the figure's height) at which a shadow has faded out.
  static const double liftFade = 0.6;

  /// A point light's reach as a multiple of its pool or glow radius (the plan's 2.5 reached
  /// only a figure standing in the pool: 4 lights one beside a lamp, T4's tuning).
  static const double reachPerRadius = 4;

  /// The mild level (a visible sun, sunny weather): squash, alpha per strength, blur and the
  /// nudge away from the sun (a share of the figure's width).
  static const double mildSquash = 0.15;
  static const double mildAlpha = 0.25;
  static const double mildBlur = 0.04;
  static const double mildNudge = 0.1;

  /// The least weather sun glow at which a day counts as a clear sky (plan lights-quick-wins,
  /// Decision 1: a cloudy or foggy day, sun glow 0.6, casts no mild shadows; a stage without a
  /// rig only since plan light-rig).
  static const double minClearSkyGlow = 0.75;

  /// The mild level's strength (its alpha's factor): a visible sun, a key too faint to cast.
  static const double visibleSunStrength = 0.6;

  /// A contact shadow (`shadow:cast` without a placed light): squash and alpha.
  static const double contactSquash = 0.12;
  static const double contactAlpha = 0.3;

  /// A looming shadow's scale (`size` big, huge).
  static const double loomBig = 1.8;
  static const double loomHuge = 2.6;
}

/// The effective strength of [light] at [caster]'s feet: its strength × its falloff (point and
/// beam: 1 − distance / reach, 0 outside a beam's lit ellipse; the key: 1).
double effectiveAt(CastLight light, ShadowCaster caster) {
  var falloff = 1.0;
  if (light.kind == CastLightKind.point || light.kind == CastLightKind.beam) {
    final reach = light.reach;
    if (reach != null && reach > 0) {
      final d = math.sqrt(math.pow(caster.footX - light.x, 2) +
          math.pow(caster.footY - light.y, 2));
      falloff = (1 - d / reach).clamp(0.0, 1.0);
    }
    if (light.lit case final lit? when light.kind == CastLightKind.beam) {
      // The figure's middle inside the beam's lit ellipse.
      final cy = caster.footY - caster.lift - caster.height / 2;
      final ex = (caster.footX - lit.x) / math.max(1, lit.rx);
      final ey = (cy - lit.y) / math.max(1, lit.ry);
      if (ex * ex + ey * ey > 1) falloff = 0;
    }
  }
  return light.strength.clamp(0.0, 1.0) * falloff;
}

/// The one rule (Decision 3): which light casts [caster]'s shadow and how it lies; null: none.
///
/// - [ShadowMode.none] and a figure that [ShadowCaster.castsNone] cast none.
/// - Otherwise the light with the highest effective strength at the feet ([effectiveAt]; not the
///   caster's own light) casts it when that is at least [ShadowTuning.minEffective]; else a key
///   gives the mild one, else none ([ShadowMode.auto]).
/// - [ShadowMode.forced]: from [forcedFrom] when given (a placed light, whatever the time; not
///   for the role carrying it), else from the real light the auto rule picks, else a contact
///   shadow under the feet.
CastShadow? castShadowOf(ShadowCaster caster, List<CastLight> lights,
    {ShadowMode mode = ShadowMode.auto,
    CastLight? forcedFrom,
    ShadowLength length = ShadowLength.normal,
    bool hardEdge = false}) {
  if (mode == ShadowMode.none || caster.castsNone) return null;
  final fade =
      math.max(0.0, 1 - caster.lift / (ShadowTuning.liftFade * caster.height));
  if (fade <= 0) return null;
  final widen = 1 + caster.lift / caster.height;
  // The role carrying the forced light casts no shadow from it; the auto rule picks its own.
  if (mode == ShadowMode.forced &&
      forcedFrom != null &&
      (forcedFrom.owner == null || forcedFrom.owner != caster.role)) {
    return _real(caster, forcedFrom, -1, math.max(forcedFrom.strength, 0.5),
        length, hardEdge, fade, widen);
  }
  var best = -1;
  var bestEffective = 0.0;
  var sun = -1;
  for (final (i, light) in lights.indexed) {
    if (light.kind == CastLightKind.key &&
        (sun < 0 || light.strength > lights[sun].strength)) {
      sun = i;
    }
    if (light.owner != null && light.owner == caster.role) continue;
    final e = effectiveAt(light, caster);
    if (e > bestEffective) {
      best = i;
      bestEffective = e;
    }
  }
  if (best >= 0 && bestEffective >= ShadowTuning.minEffective) {
    final shadow = _real(caster, lights[best], best, bestEffective, length,
        hardEdge, fade, widen);
    // At the rim of a lamp's light its shadow is no fainter than the drawn moon's would be: the
    // lamp is the stronger light there.
    final key = sun < 0 ? null : lights[sun];
    if (key == null ||
        key.gentle <= 0 ||
        lights[best].kind == CastLightKind.key ||
        effectiveAt(key, caster) < ShadowTuning.minEffective) {
      return shadow;
    }
    final least =
        _keyAlpha(effectiveAt(key, caster)) * fade * key.shown * key.gentle;
    return _withAlpha(shadow, math.max(shadow.alpha, least));
  }
  if (mode == ShadowMode.forced) {
    final blur = caster.height *
        (hardEdge ? ShadowTuning.blurHard : ShadowTuning.blurSoft);
    return (
      light: -1,
      shear: 0,
      squash: ShadowTuning.contactSquash,
      alpha: ShadowTuning.contactAlpha * fade,
      blur: blur,
      dx: 0,
      dy: 0,
      widen: widen,
      mild: false,
    );
  }
  if (sun >= 0) {
    final s = lights[sun];
    final nudge = s.x.isNaN
        ? 0.0
        : (caster.footX >= s.x ? 1 : -1) *
            ShadowTuning.mildNudge *
            caster.width;
    return (
      light: sun,
      shear: 0,
      squash: ShadowTuning.mildSquash,
      alpha: ShadowTuning.mildAlpha *
          ShadowTuning.visibleSunStrength *
          fade *
          s.shown,
      blur: caster.height * ShadowTuning.mildBlur,
      dx: caster.view == CasterView.top ? nudge * 0.5 : nudge,
      dy: caster.view == CasterView.top
          ? ShadowTuning.topOffset * math.max(caster.width, caster.height)
          : 0,
      widen: widen,
      mild: true,
    );
  }
  return null;
}

CastShadow _real(
    ShadowCaster caster,
    CastLight light,
    int index,
    double effective,
    ShadowLength length,
    bool hardEdge,
    double fade,
    double widen) {
  final blur = caster.height *
      (hardEdge ? ShadowTuning.blurHard : ShadowTuning.blurSoft);
  if (light.kind == CastLightKind.key) {
    return _byKey(caster, light, index, effective, blur, fade, widen);
  }
  final alpha = math.min(ShadowTuning.maxAlpha,
          ShadowTuning.alphaPerStrength * effective.clamp(0.0, 1.0)) *
      fade;
  final lx = light.x.isNaN ? caster.footX : light.x;
  final ly = light.y.isNaN ? 0.0 : light.y;
  if (caster.view == CasterView.top) {
    // An offset drop shadow away from the light, no shear or squash.
    final vx = caster.footX - lx, vy = caster.footY - ly;
    final d = math.max(1e-6, math.sqrt(vx * vx + vy * vy));
    final off = ShadowTuning.topOffset * math.max(caster.width, caster.height);
    return (
      light: index,
      shear: 0,
      squash: 1,
      alpha: alpha,
      blur: blur,
      dx: vx / d * off,
      dy: vy / d * off,
      widen: widen,
      mild: false,
    );
  }
  final double shear;
  if (ly >= caster.footY) {
    shear = caster.footX >= lx ? ShadowTuning.maxShear : -ShadowTuning.maxShear;
  } else {
    shear = ((caster.footX - lx) /
            math.max(ShadowTuning.minDrop, caster.footY - ly))
        .clamp(-ShadowTuning.maxShear, ShadowTuning.maxShear);
  }
  final squash = switch (length) {
    ShadowLength.short => ShadowTuning.squashShort,
    ShadowLength.normal => ShadowTuning.squashNormal,
    ShadowLength.long => ShadowTuning.squashLong,
  };
  return (
    light: index,
    shear: shear,
    squash: squash,
    alpha: alpha,
    blur: blur,
    dx: 0,
    dy: 0,
    widen: widen,
    mild: false,
  );
}

/// The shear and squash of a key at [arc] degrees (plan light-rig, "The shadows follow"): the
/// shear `cos(arc) ÷ max(sin(arc), 0.16)` (x per y, away from the key: positive from a key at
/// the left), clamped to [ShadowTuning.maxShear]; the squash from
/// [ShadowTuning.contactSquash] overhead (a short shadow under the feet at noon) to
/// [ShadowTuning.maxSquash] at the horizon.
({double shear, double squash}) keyShadowShape(double arc) {
  final a = arc * math.pi / 180;
  final sine = math.sin(a);
  return (
    shear: (math.cos(a) / math.max(sine, ShadowTuning.minKeySine))
        .clamp(-ShadowTuning.maxShear, ShadowTuning.maxShear),
    squash: (ShadowTuning.contactSquash +
            (ShadowTuning.maxSquash - ShadowTuning.contactSquash) *
                (1 - sine.clamp(0.0, 1.0)))
        .clamp(ShadowTuning.contactSquash, ShadowTuning.maxSquash),
  );
}

/// The shape of a drawn moon's shadow in a time without a key of its own: away from the moon like
/// [keyShadowShape], but leaning further ([ShadowTuning.moonLean]) and longer the more it leans, at
/// most a lamp's length. A moon is drawn high in the picture, where the sun's shape is a noon's: a short
/// one under the feet that doesn't show where the light comes from. [gentle] (0..1) is the way
/// from the sun's shape to it: on the change from a moonlit night nothing jumps.
({double shear, double squash}) moonShadowShape(double arc, double gentle) {
  final key = keyShadowShape(arc);
  if (gentle <= 0) return key;
  final a = arc * math.pi / 180;
  final sine = math.sin(a).clamp(0.0, 1.0);
  final shear = (ShadowTuning.moonLean *
          math.cos(a) /
          math.max(sine, ShadowTuning.minKeySine))
      .clamp(-ShadowTuning.maxShear, ShadowTuning.maxShear);
  final squash = ShadowTuning.moonSquashLeast +
      (ShadowTuning.squashNormal - ShadowTuning.moonSquashLeast) *
          math.min(1.0, shear.abs() / ShadowTuning.moonLongShear);
  return (
    shear: key.shear + (shear - key.shear) * gentle,
    squash: key.squash + (squash - key.squash) * gentle,
  );
}

CastShadow _withAlpha(CastShadow s, double alpha) => (
      light: s.light,
      shear: s.shear,
      squash: s.squash,
      alpha: alpha,
      blur: s.blur,
      dx: s.dx,
      dy: s.dy,
      widen: s.widen,
      mild: s.mild,
    );

/// A key's real shadow's alpha by its [effective] strength.
double _keyAlpha(double effective) => math.min(
    ShadowTuning.maxAlpha,
    ShadowTuning.keyAlphaBase +
        ShadowTuning.keyAlphaPerStrength * effective.clamp(0.0, 1.0));

CastShadow _byKey(ShadowCaster caster, CastLight light, int index,
    double effective, double blur, double fade, double widen) {
  final alpha = _keyAlpha(effective) * fade * light.shown;
  final arc = light.arc.isNaN ? 90.0 : light.arc;
  if (caster.view == CasterView.top) {
    // An offset drop shadow away from the key, no shear or squash.
    final a = arc * math.pi / 180;
    final off = ShadowTuning.topOffset * math.max(caster.width, caster.height);
    return (
      light: index,
      shear: 0,
      squash: 1,
      alpha: alpha,
      blur: blur,
      dx: math.cos(a) * off,
      dy: math.max(0.3, math.sin(a)) * off,
      widen: widen,
      mild: false,
    );
  }
  final shape = moonShadowShape(arc, light.gentle);
  return (
    light: index,
    shear: shape.shear,
    squash: shape.squash,
    alpha: alpha,
    blur: blur,
    dx: 0,
    dy: 0,
    widen: widen,
    mild: false,
  );
}

/// What signals a visible sun or sunny weather (Outcome 1): a drawn sun shown on stage
/// ([drawnSun]), a clear sky by day ([clearSky]: not night, a weather that doesn't hide the sun;
/// plan lights-quick-wins, Decision 1, in place of the corner sun), a `light:sun` effect from
/// `scene` or `sky` ([sunEffect]), the weather `sunny` by day ([sunnyWeather]).
typedef SunSignals = ({
  bool drawnSun,
  bool clearSky,
  bool sunEffect,
  bool sunnyWeather,
});

/// The mild level's light for [signals] on a stage without a rig (null: none of them): a key
/// overhead too faint to cast (strength 0), at the sun's place ([x], [y]) when known.
CastLight? mildSunOf(SunSignals signals,
    {double x = double.nan, double y = double.nan}) {
  final visible = signals.drawnSun || signals.clearSky || signals.sunEffect;
  if (!visible && !signals.sunnyWeather) return null;
  return castLight(CastLightKind.key, x: x, y: y, strength: 0, arc: 90);
}

/// Where a looming shadow stands: its feet on the backdrop ([x], [y]), its [scale] (of the
/// figure's size) and the shift away from a placed light ([dx]).
typedef LoomingPlace = ({double x, double y, double scale, double dx});

/// Where a looming shadow of [caster] stands (null: a role not on stage, at [atX]/[atY], else
/// the middle of the stage), [size] times as big, shifted away from a placed [light] (the key
/// at a drawn sun or moon's place too; not the mild sun, strength 0).
LoomingPlace loomingOf(ShadowCaster? caster, CastLight? light,
    {required double size, double? atX, double? atY}) {
  const stageW = 1600.0, stageH = 900.0;
  final x = atX ?? caster?.footX ?? stageW / 2;
  final y = atY ?? caster?.footY ?? stageH * 0.8;
  final width = caster?.width ?? stageH * 0.35 * 0.6;
  var dx = 0.0;
  if (light != null &&
      !light.x.isNaN &&
      (light.kind != CastLightKind.key || light.strength > 0)) {
    dx = (x >= light.x ? 1 : -1) * 0.25 * width * size;
  }
  return (x: x, y: y, scale: size, dx: dx);
}
