// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../domain/star_sky.dart';

/// One star of a [StarLights]: where it stands in the picture ([u], [v]: fractions of its
/// width and height), its core's radius (stage units), its twinkle's rate and phase, and
/// whether it carries a glint (the biggest of the shining ones).
typedef StarPoint = ({
  double u,
  double v,
  double core,
  double hz,
  double phase,
  bool glint
});

/// How one [StarShine] is drawn: the core's radius range (stage units), the halo's reach in
/// cores and its brightness, the stars' own brightness, and the twinkle's depth and rates.
typedef _ShineLook = ({
  double core0,
  double core1,
  double halo,
  double haloAlpha,
  double alpha,
  double depth,
  double hz0,
  double hz1
});

/// The night's stars of light (plan light-sources-and-shapes, "Stars"; owner, 2026-12-30):
/// tiny point lights in the picture's sky, rendered, no paper sprites. A seeded scatter places
/// [StarSky.count] of them in the picture's sky ([starRegion]) outside every box given to
/// [place] (the picture's scenery and what is drawn in its sky, with the margin the caller
/// gives them): a sky with little room keeps fewer stars, never one on a drawing. Each is a
/// small core with a soft halo by the sky's [StarShine], all drawn in one batch from a sprite
/// painted once.
///
/// - They stand behind the figures: a star inside a box of [cover] (the figures now) is not
///   drawn.
/// - They twinkle by their shine ([twinkle] scales it, the look's); nothing moves under
///   [reduceMotion], which also shows and hides them at once.
/// - [dim] (the weather's and the time's star factor) and the sky's level scale their
///   brightness; they fade in, and out with [stop].
/// - Without [halos] (the least detail level, ADR-0037) each is its core alone.
///
/// They are drawn above the grade like the glows and give light only to themselves; the light
/// a sky gives the scene ([StarSky.starlight]) is the lighting's, by [brightness].
class StarLights extends PositionComponent {
  StarLights({
    required this.sky,
    required this.picture,
    List<ui.Rect> avoid = const [],
    this.cover = _none,
    this.seed = 7,
    this.dim = 1,
    this.twinkle = 1,
    this.starSize = 1,
    this.reduceMotion = false,
    this.halos = true,
    bool snap = false,
    super.priority,
  }) : _fade = snap ? 1 : 0 {
    place(avoid);
  }

  static List<ui.Rect> _none() => const [];

  /// What stands in the sky.
  final StarSky sky;
  final int seed;

  /// How many stars were asked for (fewer stand when the sky is full of scenery).
  int get count => sky.count;

  /// The stage opening on the stage now (stage units); the stars move with it (a pan).
  ui.Rect picture;

  /// The boxes no star is drawn in now: the figures on stage, which they stand behind, and
  /// what is drawn in the sky where it stands now (a cloud drifts, a sun travels).
  List<ui.Rect> Function() cover;

  /// The weather's and the time's star factor (0 hides them, 1 full).
  double dim;

  /// The look's factor on the twinkle (0: still).
  double twinkle;

  /// The look's factor on the stars' size.
  final double starSize;
  bool reduceMotion;
  final bool halos;

  double _t = 0;
  double _fade;
  bool _stopping = false;
  ui.Image? _sprite;

  /// The stars that found a place.
  final List<StarPoint> stars = [];

  /// Whether they are fading out.
  bool get stopping => _stopping;

  /// Whether they have faded out (and removed themselves).
  bool get gone => _stopping && _fade <= 0;

  /// Fades them out, then removes them.
  void stop() => _stopping = true;

  /// The seconds a fade takes.
  static const double fadeSeconds = 1.5;

  _ShineLook get _look => switch (sky.shine) {
        StarShine.faint => (
            core0: 1.3,
            core1: 2.3,
            halo: 2.2,
            haloAlpha: 0.25,
            alpha: 0.6,
            depth: 0.15,
            hz0: 0.06,
            hz1: 0.18
          ),
        StarShine.twinkling => (
            core0: 1.4,
            core1: 3.0,
            halo: 3.5,
            haloAlpha: 0.3,
            alpha: 0.95,
            depth: 0.4,
            hz0: 0.2,
            hz1: 0.6
          ),
        StarShine.shining => (
            core0: 1.8,
            core1: 3.6,
            halo: 4.5,
            haloAlpha: 0.4,
            alpha: 1.0,
            depth: 0.28,
            hz0: 0.15,
            hz1: 0.5
          ),
      };

  /// Places the stars in the picture's sky ([starRegion]) outside [avoid] (stage units, as
  /// [picture] stands now). Each star draws its own places from the seed, so placing again
  /// (another view's scenery) moves only the stars that have to move.
  void place(List<ui.Rect> avoid) {
    stars.clear();
    final look = _look;
    final region = starRegion(sky);
    for (var i = 0; i < sky.count; i++) {
      final random = math.Random(seed * 7919 + i);
      final size = random.nextDouble();
      final hz = look.hz0 + random.nextDouble() * (look.hz1 - look.hz0);
      final phase = random.nextDouble() * math.pi * 2;
      double? u, v;
      for (var tries = 0; tries < 24 && u == null; tries++) {
        final x =
            region.left + random.nextDouble() * (region.right - region.left);
        // A little denser toward the top.
        final y = region.top +
            math.pow(random.nextDouble(), 1.2) * (region.bottom - region.top);
        final p = ui.Offset(
            picture.left + x * picture.width, picture.top + y * picture.height);
        if (!avoid.any((box) => box.contains(p))) {
          u = x;
          v = y.toDouble();
        }
      }
      // A sky full of scenery keeps fewer stars rather than stars on the scenery.
      if (u == null || v == null) continue;
      stars.add((
        u: u,
        v: v,
        core: (look.core0 + size * (look.core1 - look.core0)) * starSize,
        hz: hz,
        phase: phase,
        glint: sky.shine == StarShine.shining && size > 0.78,
      ));
    }
  }

  /// Where [s] stands on the stage now.
  ui.Offset stageOf(StarPoint s) => ui.Offset(
      picture.left + s.u * picture.width, picture.top + s.v * picture.height);

  /// A star's brightness now (0..1 of its own): steady without motion.
  double levelOf(StarPoint s) {
    final depth = reduceMotion ? 0.0 : (_look.depth * twinkle).clamp(0.0, 0.6);
    return 1 -
        depth * (0.5 - 0.5 * math.sin(_t * s.hz * math.pi * 2 + s.phase));
  }

  /// The brightness of the whole sky now (0..1): its fade, [dim] and the sky's level.
  double get brightness =>
      (_fade * dim.clamp(0.0, 1.0) * sky.level).clamp(0.0, 1.0);

  @override
  void update(double dt) {
    _t += dt;
    final target = _stopping ? 0.0 : 1.0;
    if (reduceMotion) {
      _fade = target;
    } else {
      final step = dt / fadeSeconds;
      _fade = _fade < target
          ? math.min(target, _fade + step)
          : math.max(target, _fade - step);
    }
    if (_stopping && _fade <= 0) removeFromParent();
  }

  @override
  void onRemove() {
    _sprite?.dispose();
    _sprite = null;
    super.onRemove();
  }

  static const double _cell = 64;

  /// The stars' sprite, painted once: a white core with its halo, and beside it the same with
  /// a thin four-pointed glint.
  ui.Image _paintSprite() {
    final look = _look;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    const r = _cell / 2;
    // The core, then a halo that falls off fast: most of its light close to the core.
    final core = halos ? 1 / look.halo : 0.7;
    final halo = halos ? look.haloAlpha : 0.5;
    for (final glint in const [false, true]) {
      final c = ui.Offset(glint ? _cell + r : r, r);
      canvas.drawCircle(
          c,
          r,
          ui.Paint()
            ..shader = ui.Gradient.radial(c, r, [
              const ui.Color(0xFFFFFFFF),
              const ui.Color(0xFFFFFFFF),
              ui.Color.from(alpha: halo, red: 1, green: 1, blue: 1),
              ui.Color.from(alpha: halo * 0.3, red: 1, green: 1, blue: 1),
              const ui.Color(0x00FFFFFF),
            ], [
              0,
              core * 0.7,
              math.min(0.9, core * 1.25),
              math.min(0.95, core * 1.25 + (1 - core * 1.25) * 0.4),
              1
            ]));
      if (!glint) continue;
      final paint = ui.Paint()..color = const ui.Color(0xB3FFFFFF);
      for (final (dx, dy) in const [(1.0, 0.0), (0.0, 1.0)]) {
        canvas.drawPath(
            ui.Path()
              ..moveTo(c.dx - dx * r, c.dy - dy * r)
              ..lineTo(c.dx + dy * r * 0.05, c.dy + dx * r * 0.05)
              ..lineTo(c.dx + dx * r, c.dy + dy * r)
              ..lineTo(c.dx - dy * r * 0.05, c.dy - dx * r * 0.05)
              ..close(),
            paint);
      }
    }
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync((_cell * 2).round(), _cell.round());
    } finally {
      picture.dispose();
    }
  }

  @override
  void render(ui.Canvas canvas) {
    final all = brightness * _look.alpha;
    if (all <= 0.01 || stars.isEmpty) return;
    final sprite = _sprite ??= _paintSprite();
    final hidden = cover();
    final colour = ui.Color(sky.colour ?? StarSky.coldWhite);
    // A glint reaches further than its star's halo.
    final reach = halos ? _look.halo : 1.4;
    final transforms = Float32List(stars.length * 4);
    final rects = Float32List(stars.length * 4);
    final colours = Int32List(stars.length);
    var n = 0;
    for (final s in stars) {
      final at = stageOf(s);
      if (hidden.any((box) => box.contains(at))) continue;
      final glint = s.glint && halos;
      final scale = s.core * reach * (glint ? 1.6 : 1) / (_cell / 2);
      transforms
        ..[n * 4] = scale
        ..[n * 4 + 1] = 0
        ..[n * 4 + 2] = at.dx - scale * _cell / 2
        ..[n * 4 + 3] = at.dy - scale * _cell / 2;
      final left = glint ? _cell : 0.0;
      rects
        ..[n * 4] = left
        ..[n * 4 + 1] = 0
        ..[n * 4 + 2] = left + _cell
        ..[n * 4 + 3] = _cell;
      colours[n] = colour
          .withValues(alpha: (all * levelOf(s)).clamp(0.0, 1.0))
          .toARGB32();
      n++;
    }
    if (n == 0) return;
    canvas.drawRawAtlas(
        sprite,
        Float32List.sublistView(transforms, 0, n * 4),
        Float32List.sublistView(rects, 0, n * 4),
        Int32List.sublistView(colours, 0, n),
        ui.BlendMode.modulate,
        null,
        ui.Paint()..blendMode = ui.BlendMode.plus);
  }
}
