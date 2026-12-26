// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

// The cast shadows of the figures (plan shadows, Decision 3; ADR-0030 amendment "Shadows"): which
// light casts a figure's shadow and how it lies, on two levels (the owner, 2026-12-24): a real
// shadow from a real light that lights the scene (the low sun of a sunrise or sunset, the
// moonlight, a beam, a light with a placed source, a drawn lamp keeping a pool in the dark), a
// mild soft one under the feet when a sun is visible or the weather is sunny, none otherwise.
// Pure Dart in stage units (1600 × 900, y down); the stage gathers the inputs and draws.

/// What kind of light a [CastLight] is.
enum CastLightKind {
  /// A light at a place (a light effect with a placed source, a drawn lamp, candle, fire or
  /// window keeping a pool in the dark): its falloff counts.
  point,

  /// The low sun of a sunrise or sunset (the whole stage).
  lowSun,

  /// The moonlight of a moonlit night (the whole stage).
  moon,

  /// A beam from its origin onto what it aims at (a light step, a light effect `shape:beam`).
  beam,

  /// A visible sun or sunny weather: the mild level, a soft shadow under the feet.
  sun,
}

/// A light that may cast shadows: its [kind], where it shines from ([x], [y]; NaN for a `sun`
/// without a known place), its [strength] (0..1), how far it lights ([reach], point and beam;
/// null: the whole stage), whose light it is ([owner]: the role carrying it, a source key; that
/// role casts no shadow from it), and for a beam the ellipse it lights ([lit]: the figures inside
/// it cast).
typedef CastLight = ({
  CastLightKind kind,
  double x,
  double y,
  double strength,
  double? reach,
  String? owner,
  ({double x, double y, double rx, double ry})? lit,
});

/// A [CastLight] with the optional parts left out.
CastLight castLight(CastLightKind kind,
        {double x = double.nan,
        double y = double.nan,
        double strength = 1,
        double? reach,
        String? owner,
        ({double x, double y, double rx, double ry})? lit}) =>
    (
      kind: kind,
      x: x,
      y: y,
      strength: strength,
      reach: reach,
      owner: owner,
      lit: lit,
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

  /// The squash by length, and the low sun's factor on it (clamped to [maxSquash]).
  static const double squashShort = 0.2;
  static const double squashNormal = 0.35;
  static const double squashLong = 0.55;
  static const double lowSunSquash = 1.4;
  static const double maxSquash = 0.6;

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
  /// Decision 1: a cloudy or foggy day, sun glow 0.6, casts no mild shadows).
  static const double minClearSkyGlow = 0.75;

  /// The sun light's strength for a visible sun and for sunny weather.
  static const double visibleSunStrength = 0.6;
  static const double sunnyWeatherStrength = 0.8;

  /// A contact shadow (`shadow:cast` without a placed light): squash and alpha.
  static const double contactSquash = 0.12;
  static const double contactAlpha = 0.3;

  /// A looming shadow's scale (`size` big, huge).
  static const double loomBig = 1.8;
  static const double loomHuge = 2.6;
}

/// The effective strength of [light] at [caster]'s feet: its strength × its falloff (point and
/// beam: 1 − distance / reach, 0 outside a beam's lit ellipse; the time's lights: 1).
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
/// - Otherwise the real light with the highest effective strength at the feet ([effectiveAt];
///   not the caster's own light) casts it when that is at least [ShadowTuning.minEffective];
///   else a `sun` light gives the mild one, else none ([ShadowMode.auto]).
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
    if (light.kind == CastLightKind.sun) {
      if (sun < 0 || light.strength > lights[sun].strength) sun = i;
      continue;
    }
    if (light.owner != null && light.owner == caster.role) continue;
    final e = effectiveAt(light, caster);
    if (e > bestEffective) {
      best = i;
      bestEffective = e;
    }
  }
  if (best >= 0 && bestEffective >= ShadowTuning.minEffective) {
    return _real(caster, lights[best], best, bestEffective, length, hardEdge,
        fade, widen);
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
      alpha: ShadowTuning.mildAlpha * s.strength.clamp(0.0, 1.0) * fade,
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
  final alpha = math.min(ShadowTuning.maxAlpha,
          ShadowTuning.alphaPerStrength * effective.clamp(0.0, 1.0)) *
      fade;
  final blur = caster.height *
      (hardEdge ? ShadowTuning.blurHard : ShadowTuning.blurSoft);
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
  var squash = switch (length) {
    ShadowLength.short => ShadowTuning.squashShort,
    ShadowLength.normal => ShadowTuning.squashNormal,
    ShadowLength.long => ShadowTuning.squashLong,
  };
  if (light.kind == CastLightKind.lowSun) {
    squash =
        math.min(ShadowTuning.maxSquash, squash * ShadowTuning.lowSunSquash);
  }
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

/// The mild level's `sun` light for [signals] (null: none of them), at the sun's place ([x],
/// [y]) when known.
CastLight? mildSunOf(SunSignals signals,
    {double x = double.nan, double y = double.nan}) {
  final visible = signals.drawnSun || signals.clearSky || signals.sunEffect;
  if (!visible && !signals.sunnyWeather) return null;
  final strength = signals.sunnyWeather
      ? ShadowTuning.sunnyWeatherStrength
      : ShadowTuning.visibleSunStrength;
  return castLight(CastLightKind.sun, x: x, y: y, strength: strength);
}

/// Where a looming shadow stands: its feet on the backdrop ([x], [y]), its [scale] (of the
/// figure's size) and the shift away from a placed light ([dx]).
typedef LoomingPlace = ({double x, double y, double scale, double dx});

/// Where a looming shadow of [caster] stands (null: a role not on stage, at [atX]/[atY], else
/// the middle of the stage), [size] times as big, shifted away from a placed [light].
LoomingPlace loomingOf(ShadowCaster? caster, CastLight? light,
    {required double size, double? atX, double? atY}) {
  const stageW = 1600.0, stageH = 900.0;
  final x = atX ?? caster?.footX ?? stageW / 2;
  final y = atY ?? caster?.footY ?? stageH * 0.8;
  final width = caster?.width ?? stageH * 0.35 * 0.6;
  var dx = 0.0;
  if (light != null && !light.x.isNaN && light.kind != CastLightKind.sun) {
    dx = (x >= light.x ? 1 : -1) * 0.25 * width * size;
  }
  return (x: x, y: y, scale: size, dx: dx);
}
