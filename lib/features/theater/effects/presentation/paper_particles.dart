// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart';

import '../domain/effect_look.dart';
import '../domain/effect_palette.dart';
import '../domain/effect_rules.dart';
import 'paper_shapes.dart';

/// How one kind's particles are born and move (stage units, seconds at pace 1).
final class ParticleRecipe {
  const ParticleRecipe({
    required this.shapes,
    required this.count,
    required this.life,
    required this.size,
    this.velocity = (0.0, 0.0),
    this.velocitySpread = (0.0, 0.0),
    this.gravity = 0,
    this.sway = 0,
    this.swayHz = 0,
    this.spin = 0,
    this.twinkleHz = 0,
    this.burst = false,
    this.from = SpawnEdge.inside,
    this.alignToMotion = false,
    this.cellSize = 64,
    this.alpha = 1,
    this.spreadDeg = 0,
    this.bounceAt,
  });

  final List<PaperShape> shapes;

  /// Particles alive at intensity 1 (before the caps).
  final int count;

  /// Seconds a particle lives, (min, max).
  final (double, double) life;

  /// Drawn size in stage units, (min, max); intensity widens the spread.
  final (double, double) size;
  final (double, double) velocity;
  final (double, double) velocitySpread;
  final double gravity;

  /// Sideways sway (units) and its frequency (Hz).
  final double sway;
  final double swayHz;

  /// Spin in radians per second, ± this.
  final double spin;

  /// Twinkle: the size pulses at this frequency (0 = none).
  final double twinkleHz;

  /// One burst at the start (a sparkle) instead of a steady stream (rain).
  final bool burst;
  final SpawnEdge from;

  /// Turn each particle along its motion (rain drops, dashes).
  final bool alignToMotion;
  final double cellSize;
  final double alpha;

  /// Turns each particle's velocity by up to ± half this many degrees (the toolkit's spread,
  /// plan looks-spike, item 8); 0 = the velocity spread box only.
  final double spreadDeg;

  /// The ground line (stage units from the top) falling particles bounce on, at a third of
  /// their speed (hail, plan effects-round-2); null for none.
  final double? bounceAt;
}

/// Where new particles appear in the field's area.
enum SpawnEdge { inside, top, left, right }

/// A field of paper particles over [area] (stage units): rain, snow, wind-blown leaves, clouds
/// or a sparkle. Every particle is a cut-out from a [PaperAtlas]; the whole field draws in one
/// `drawRawAtlas` call.
///
/// [EffectStyle.paper] moves in steps of 1/12 s, like a stop-motion puppet show;
/// [EffectStyle.crayon] moves smoothly. Under [reduceMotion] a few cut-outs stand still where
/// they appear and only fade (falling and flying particles don't move). A burst ends by itself;
/// a stream runs until [stop] (or its [EffectLook.duration]), then its particles fade out and
/// the field removes itself.
class PaperParticles extends PositionComponent {
  PaperParticles({
    required this.look,
    required this.recipe,
    required this.area,
    ParticleBudget? budget,
    this.reduceMotion = false,
    this.sprite,
    ui.Rect? bounds,
    int seed = 0,
    super.priority,
  })  : budget = budget ?? ParticleBudget(),
        bounds = bounds ?? area,
        _random = math.Random(seed),
        super(position: Vector2.zero());

  final EffectLook look;
  final ParticleRecipe recipe;
  final ui.Rect area;

  /// Where the particles may fly before they are gone (default [area]; the toolkit's
  /// particles start at a point and fly over the whole stage).
  final ui.Rect bounds;
  final ParticleBudget budget;
  final bool reduceMotion;

  /// A sprite every particle shows instead of the recipe's cut-outs (plan looks-spike, item 8):
  /// a box ([source], pixels) of a figure's cut-out or the backdrop ([image], the caller's).
  final ({ui.Image image, ui.Rect source})? sprite;
  final math.Random _random;

  /// Seconds of a step in the paper style's stop-motion.
  static const double stepSeconds = 1 / 12;

  /// Fade in and out of a particle, seconds.
  static const double _fade = 0.35;

  /// Particles standing still under reduced motion.
  static const int stillCount = 8;

  late final PaperAtlas _atlas;
  late final int _target;

  // Particle state, one slot per particle (structure of arrays).
  late final Float32List _x, _y, _vx, _vy, _angle, _spin, _size, _age, _life;
  late final Float32List _phase;
  late final Int32List _cell;
  late final List<bool> _alive;

  // What drawRawAtlas draws: rebuilt every frame (crayon) or every step (paper).
  late final Float32List _transforms, _rects;
  late final Int32List _colors;
  int _drawn = 0;

  double _clock = 0;
  double _stepClock = 0;
  double _spawnDebt = 0;
  bool _stopping = false;
  bool _spawnedBurst = false;
  double _stopClock = 0;

  /// The particles alive now.
  int get alive => _alive.where((a) => a).length;

  /// The particles this field keeps alive at most: its kind's count × intensity, within the
  /// per-effect cap (a few under reduced motion).
  int get target => _target;

  /// Whether it is fading out (stopped, or its burst or duration is over).
  bool get stopping => _stopping;

  @override
  Future<void> onLoad() async {
    final palette = look.palette.isEmpty
        ? effectPalette(look.kind, const [], mood: look.mood)
        : look.palette;
    final sprite = this.sprite;
    _atlas = sprite != null
        ? PaperAtlas.sprite(
            image: sprite.image,
            source: sprite.source,
            shapes: recipe.shapes,
            tints: look.palette,
            cellSize: recipe.cellSize,
          )
        : PaperAtlas.build(
            shapes: recipe.shapes,
            palette: palette,
            style: look.style,
            cellSize: recipe.cellSize,
            seed: _random.nextInt(1 << 20),
          );
    final wanted = (recipe.count * (0.25 + 0.75 * look.intensity)).round();
    _target = reduceMotion
        ? math.min(stillCount, wanted)
        : math.min(ParticleBudget.perEffect, math.max(1, wanted));
    final n = _target;
    _x = Float32List(n);
    _y = Float32List(n);
    _vx = Float32List(n);
    _vy = Float32List(n);
    _angle = Float32List(n);
    _spin = Float32List(n);
    _size = Float32List(n);
    _age = Float32List(n);
    _life = Float32List(n);
    _phase = Float32List(n);
    _cell = Int32List(n);
    _alive = List.filled(n, false);
    _transforms = Float32List(n * 4);
    _rects = Float32List(n * 4);
    _colors = Int32List(n);
    // A stream starts with the stage already partly filled (rain doesn't start at the top edge
    // only), a burst all at once.
    if (!recipe.burst && !reduceMotion) {
      final prefill = (n * 0.6).round();
      for (var i = 0; i < prefill; i++) {
        _spawn(prewarm: true);
      }
    }
  }

  @override
  void onRemove() {
    budget.give(alive);
    _atlas.dispose();
    super.onRemove();
  }

  /// What the last frame drew: per particle its RSTransform (scos, ssin, tx, ty).
  @visibleForTesting
  List<double> get debugTransforms => _transforms.sublist(0, _drawn * 4);

  /// Stops spawning; the particles alive fade out, then the field removes itself.
  void stop() => _stopping = true;

  double _between((double, double) range) =>
      range.$1 + _random.nextDouble() * (range.$2 - range.$1);

  bool _spawn({bool prewarm = false}) {
    final slot = _alive.indexOf(false);
    if (slot < 0 || !budget.take()) return false;
    final pace = look.pace;
    final edge = reduceMotion ? SpawnEdge.inside : recipe.from;
    final dir = look.directionDeg;
    var (vx, vy) = (
      (recipe.velocity.$1 +
              (_random.nextDouble() * 2 - 1) * recipe.velocitySpread.$1) *
          pace,
      (recipe.velocity.$2 +
              (_random.nextDouble() * 2 - 1) * recipe.velocitySpread.$2) *
          pace,
    );
    if (dir != null && recipe.from != SpawnEdge.inside) {
      // Turn the recipe's velocity to the asked direction, keeping its speed.
      final speed = math.sqrt(vx * vx + vy * vy);
      final a = dir * math.pi / 180;
      vx = speed * math.cos(a);
      vy = speed * math.sin(a);
    }
    if (recipe.spreadDeg > 0) {
      final turn =
          (_random.nextDouble() - 0.5) * recipe.spreadDeg * math.pi / 180;
      final c = math.cos(turn), s = math.sin(turn);
      (vx, vy) = (vx * c - vy * s, vx * s + vy * c);
    }
    final life = _between(recipe.life) / pace;
    final spread = 0.4 + 0.6 * look.intensity;
    final mid = (recipe.size.$1 + recipe.size.$2) / 2;
    final half = (recipe.size.$2 - recipe.size.$1) / 2 * spread;
    _size[slot] = mid + (_random.nextDouble() * 2 - 1) * half;
    final margin = _size[slot];
    double x, y;
    switch (edge) {
      case SpawnEdge.inside:
        x = area.left + _random.nextDouble() * area.width;
        y = area.top + _random.nextDouble() * area.height;
      case SpawnEdge.top:
        // Upwind of the area, so slanted rain covers it all.
        final reach = vy > 0 ? area.height * vx / vy : 0.0;
        x = area.left -
            math.max(0, reach) +
            _random.nextDouble() * (area.width + reach.abs());
        y = area.top - margin;
      case SpawnEdge.left || SpawnEdge.right:
        final fromLeft = (edge == SpawnEdge.left) == (vx >= 0);
        x = fromLeft ? area.left - margin : area.right + margin;
        y = area.top + _random.nextDouble() * area.height;
    }
    var age = 0.0;
    if (prewarm) {
      // Somewhere along its way already.
      age = _random.nextDouble() * life * 0.9;
      x += vx * age;
      y += vy * age + recipe.gravity * age * age / 2;
    }
    _alive[slot] = true;
    _x[slot] = x;
    _y[slot] = y;
    _vx[slot] = reduceMotion ? 0 : vx;
    _vy[slot] = reduceMotion ? 0 : vy;
    _spin[slot] =
        reduceMotion ? 0 : (_random.nextDouble() * 2 - 1) * recipe.spin;
    _angle[slot] = recipe.alignToMotion
        ? math.atan2(vy, vx) - math.pi / 2
        : (_random.nextDouble() * 2 - 1) * math.pi / 6;
    _age[slot] = age;
    _life[slot] = life;
    _phase[slot] = _random.nextDouble() * math.pi * 2;
    _cell[slot] = _random.nextInt(1 << 20);
    return true;
  }

  @override
  void update(double dt) {
    _clock += dt;
    final duration = look.duration;
    if (!_stopping) {
      if (recipe.burst || reduceMotion) {
        if (!_spawnedBurst) {
          _spawnedBurst = true;
          for (var i = 0; i < _target; i++) {
            if (!_spawn()) break;
          }
        }
        final ends = duration == null
            ? (recipe.burst ? recipe.life.$2 / look.pace : null)
            : duration.inMicroseconds / 1e6;
        if (ends != null && _clock >= ends) _stopping = true;
      } else {
        // A steady stream: new particles as fast as they live (a little faster, as some leave
        // the area early), never more than the target.
        final lifeMean = (recipe.life.$1 + recipe.life.$2) / 2 / look.pace;
        _spawnDebt += dt * _target / lifeMean * 1.5;
        while (_spawnDebt >= 1 && alive < _target) {
          _spawnDebt -= 1;
          if (!_spawn()) break;
        }
        if (_spawnDebt > 1) _spawnDebt = 1;
        if (duration != null && _clock >= duration.inMicroseconds / 1e6) {
          _stopping = true;
        }
      }
    }
    if (_stopping) _stopClock += dt;

    final gravity = recipe.gravity * look.pace * look.pace;
    var died = 0;
    for (var i = 0; i < _alive.length; i++) {
      if (!_alive[i]) continue;
      _age[i] += dt;
      _vy[i] += gravity * dt;
      _x[i] += _vx[i] * dt;
      final above = _y[i];
      _y[i] += _vy[i] * dt;
      if (recipe.bounceAt case final ground?
          when _vy[i] > 0 && above <= ground && _y[i] > ground) {
        _y[i] = ground;
        _vy[i] = -_vy[i] * 0.3;
        _vx[i] *= 0.6;
      }
      _angle[i] += _spin[i] * dt;
      final gone = !reduceMotion &&
          (_age[i] >= _life[i] ||
              _y[i] - _size[i] > bounds.bottom + 40 ||
              _x[i] - _size[i] > bounds.right + 200 ||
              _x[i] + _size[i] < bounds.left - 200);
      final faded = _stopping && _stopClock >= _fade;
      if (gone || faded) {
        _alive[i] = false;
        died++;
      }
    }
    budget.give(died);
    if (_stopping && _stopClock >= _fade) {
      removeFromParent();
      return;
    }
    if (look.style == EffectStyle.paper && !reduceMotion) {
      _stepClock += dt;
      if (_stepClock < stepSeconds && _drawn > 0) return;
      _stepClock %= stepSeconds;
    }
    _rebuild();
  }

  /// Writes what [render] draws from the particle state.
  void _rebuild() {
    final cell = _atlas.cellSize;
    final pace = look.pace;
    final wobble = look.style == EffectStyle.crayon;
    var n = 0;
    for (var i = 0; i < _alive.length; i++) {
      if (!_alive[i]) continue;
      final shape = recipe.shapes[_cell[i] % recipe.shapes.length];
      final r = _atlas.cell(shape, _cell[i] ~/ 7, _cell[i] ~/ 3);
      var size = _size[i];
      if (recipe.twinkleHz > 0 && !reduceMotion) {
        size *= 0.75 +
            0.3 *
                math.sin(
                    _phase[i] + _clock * 2 * math.pi * recipe.twinkleHz * pace);
      }
      var x = _x[i], y = _y[i];
      if (recipe.sway > 0 && !reduceMotion) {
        x += recipe.sway *
            math.sin(_phase[i] + _clock * 2 * math.pi * recipe.swayHz * pace);
      }
      var angle = _angle[i];
      if (wobble && !reduceMotion) {
        angle += 0.08 * math.sin(_phase[i] * 3 + _clock * 9);
      }
      // Fade in at birth, out at the end of life or when the field stops.
      final age = _age[i], life = _life[i];
      var alpha = recipe.alpha;
      alpha *= math.min(1.0, age / _fade);
      if (!reduceMotion && recipe.burst) {
        alpha *= math.min(1.0, (life - age) / (life * 0.4)).clamp(0.0, 1.0);
      }
      if (_stopping) alpha *= (1 - _stopClock / _fade).clamp(0.0, 1.0);
      final scale = size / cell;
      final scos = scale * math.cos(angle), ssin = scale * math.sin(angle);
      final o = n * 4;
      _transforms
        ..[o] = scos
        ..[o + 1] = ssin
        // Translate so the cell's centre lands on (x, y).
        ..[o + 2] = x - scos * cell / 2 + ssin * cell / 2
        ..[o + 3] = y - ssin * cell / 2 - scos * cell / 2;
      _rects
        ..[o] = r.left
        ..[o + 1] = r.top
        ..[o + 2] = r.right
        ..[o + 3] = r.bottom;
      final a = (alpha.clamp(0.0, 1.0) * 255).round();
      _colors[n] = a << 24 | a << 16 | a << 8 | a;
      n++;
    }
    _drawn = n;
  }

  static final ui.Paint _paint = ui.Paint()
    ..filterQuality = ui.FilterQuality.low;

  @override
  void render(ui.Canvas canvas) {
    if (_drawn == 0) return;
    canvas.drawRawAtlas(
      _atlas.image,
      Float32List.sublistView(_transforms, 0, _drawn * 4),
      Float32List.sublistView(_rects, 0, _drawn * 4),
      Int32List.sublistView(_colors, 0, _drawn),
      ui.BlendMode.modulate,
      null,
      _paint,
    );
  }
}

/// The particle recipe of a particle [kind] (sparkle, rain, wind, clouds, snow) in [style].
ParticleRecipe recipeFor(EffectKind kind, EffectStyle style) {
  final paper = style == EffectStyle.paper;
  return switch (kind) {
    EffectKind.sparkle => ParticleRecipe(
        shapes: paper
            ? const [PaperShape.star, PaperShape.dot]
            : const [PaperShape.star, PaperShape.flake],
        count: 70,
        life: (1.4, 2.4),
        size: (26, 64),
        velocity: (0, -40),
        velocitySpread: (40, 40),
        spin: 1.2,
        twinkleHz: 2.5,
        burst: true,
      ),
    EffectKind.rain => ParticleRecipe(
        shapes: paper ? const [PaperShape.drop] : const [PaperShape.dash],
        count: 140,
        life: (1.0, 1.4),
        size: paper ? (16, 28) : (28, 46),
        velocity: (120, 900),
        velocitySpread: (20, 120),
        from: SpawnEdge.top,
        alignToMotion: true,
        alpha: 0.85,
      ),
    EffectKind.snow => const ParticleRecipe(
        shapes: [PaperShape.flake],
        count: 110,
        life: (8, 12),
        size: (18, 40),
        velocity: (10, 90),
        velocitySpread: (15, 30),
        sway: 26,
        swayHz: 0.45,
        spin: 0.8,
        from: SpawnEdge.top,
      ),
    EffectKind.wind => ParticleRecipe(
        shapes: paper
            ? const [PaperShape.leaf, PaperShape.scrap]
            : const [PaperShape.dash, PaperShape.leaf],
        count: 36,
        life: (3, 4.5),
        size: (22, 42),
        velocity: (520, 0),
        velocitySpread: (160, 60),
        sway: 30,
        swayHz: 1.4,
        spin: 6,
        from: SpawnEdge.left,
      ),
    EffectKind.clouds => const ParticleRecipe(
        shapes: [PaperShape.cloud],
        count: 7,
        life: (60, 80),
        size: (220, 380),
        velocity: (26, 0),
        velocitySpread: (8, 0),
        from: SpawnEdge.left,
        cellSize: 192,
        alpha: 0.92,
      ),
    _ => throw ArgumentError.value(kind, 'kind', 'has no particles'),
  };
}
