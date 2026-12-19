// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart';

import '../domain/effect_look.dart';
import '../domain/effect_rules.dart';
import '../domain/light_rules.dart';
import 'paper_shapes.dart';

/// The directed particles of the lighting spike (item 9).
enum DirectedKind {
  /// A stream of stars and dots from one point or figure to another, ending in a small burst.
  magic,

  /// A burst of dashes and scraps flying out in one direction (a bump, a crash, a landing).
  impact,

  /// Puffs rising and drifting with the wind, growing and fading.
  smoke,
}

/// Directed particles (plan lighting-spike, item 9; a prototype, not mounted by the stage): paper
/// cut-outs from one [PaperAtlas] in one `drawRawAtlas` call, sharing the stage's
/// [ParticleBudget] (each effect at most [ParticleBudget.perEffect]). [EffectStyle.paper] moves
/// in steps of 1/12 s, [EffectStyle.crayon] smoothly. Under [reduceMotion] a magic stream shows
/// only its end burst standing still, an impact a few still scraps, smoke a few still puffs; each
/// fades.
class DirectedParticles extends PositionComponent {
  DirectedParticles({
    required this.kind,
    required this.from,
    this.to,
    this.directionDeg = 0,
    this.palette = const [],
    this.strength = LightStrength.normal,
    this.style = EffectStyle.paper,
    this.mood = EffectMood.cheerful,
    ParticleBudget? budget,
    this.reduceMotion = false,
    this.seconds,
    int seed = 0,
    super.priority,
  })  : budget = budget ?? ParticleBudget(),
        _random = math.Random(seed);

  final DirectedKind kind;

  /// Where the particles start (stage units).
  final ui.Offset from;

  /// Where a magic stream goes (stage units); null = 500 units along [directionDeg].
  final ui.Offset? to;

  /// The direction of an impact and the drift of smoke (degrees, clockwise from "to the right").
  final double directionDeg;

  /// ARGB colours, most important first; empty = the kind's own.
  final List<int> palette;
  final LightStrength strength;
  final EffectStyle style;
  final EffectMood mood;
  final ParticleBudget budget;
  final bool reduceMotion;

  /// How long a magic stream or smoke spawns; null = the kind's own (magic 1.4 s, smoke 3 s).
  final double? seconds;
  final math.Random _random;

  static const int _max = ParticleBudget.perEffect;

  late final PaperAtlas _atlas;
  late final List<PaperShape> _shapes;
  final Float32List _x = Float32List(_max),
      _y = Float32List(_max),
      _vx = Float32List(_max),
      _vy = Float32List(_max),
      _t = Float32List(_max),
      _speed = Float32List(_max),
      _size = Float32List(_max),
      _grow = Float32List(_max),
      _age = Float32List(_max),
      _life = Float32List(_max),
      _angle = Float32List(_max),
      _spin = Float32List(_max),
      _phase = Float32List(_max);
  final Int32List _cell = Int32List(_max);
  final List<bool> _alive = List.filled(_max, false);
  // 0 = flying free, 1 = following the magic path.
  final Uint8List _onPath = Uint8List(_max);
  final Float32List _transforms = Float32List(_max * 4),
      _rects = Float32List(_max * 4);
  final Int32List _colors = Int32List(_max);
  int _drawn = 0;
  double _clock = 0, _stepClock = 0, _spawnDebt = 0;
  bool _burstDone = false, _arrived = false;

  /// The particles alive now.
  int get alive => _alive.where((a) => a).length;

  double get _spawnSeconds =>
      seconds ??
      switch (kind) {
        DirectedKind.magic => 1.4,
        DirectedKind.impact => 0,
        DirectedKind.smoke => 3.0,
      };

  ui.Offset get _end {
    if (to case final t?) return t;
    final a = directionDeg * math.pi / 180;
    return from + ui.Offset(math.cos(a), math.sin(a)) * 500;
  }

  /// The magic path: a curve from [from] to the end, bulging upward.
  ui.Offset _pathAt(double t) {
    final end = _end;
    final mid = (from + end) / 2;
    final lift = (end - from).distance * 0.35 + 40;
    final control = mid - ui.Offset(0, lift);
    final u = 1 - t;
    return from * (u * u) + control * (2 * u * t) + end * (t * t);
  }

  @override
  Future<void> onLoad() async {
    final colours = palette.isNotEmpty
        ? palette
        : switch (kind) {
            DirectedKind.magic => const [0xFFFFD54A, 0xFFFF8FB1, 0xFF8FD3FF],
            DirectedKind.impact => const [0xFFFFF6D8, 0xFFFFC94D, 0xFF8A94A6],
            DirectedKind.smoke => const [0xFFB9BEC7, 0xFFD9DCE1, 0xFF8A94A6],
          };
    _shapes = switch (kind) {
      DirectedKind.magic => style == EffectStyle.paper
          ? const [PaperShape.star, PaperShape.dot]
          : const [PaperShape.star, PaperShape.flake],
      DirectedKind.impact => style == EffectStyle.paper
          ? const [PaperShape.star, PaperShape.scrap, PaperShape.dot]
          : const [PaperShape.star, PaperShape.dash, PaperShape.dot],
      DirectedKind.smoke => const [PaperShape.cloud],
    };
    _atlas = PaperAtlas.build(
      shapes: _shapes,
      palette: colours,
      style: style,
      cellSize: kind == DirectedKind.smoke ? 128 : 64,
      seed: _random.nextInt(1 << 20),
    );
  }

  @override
  void onRemove() {
    budget.give(alive);
    _atlas.dispose();
    super.onRemove();
  }

  int _slot() {
    final slot = _alive.indexOf(false);
    if (slot < 0 || !budget.take()) return -1;
    _alive[slot] = true;
    _onPath[slot] = 0;
    _age[slot] = 0;
    _angle[slot] = (_random.nextDouble() * 2 - 1) * 0.5;
    _spin[slot] = reduceMotion ? 0 : (_random.nextDouble() * 2 - 1) * 2;
    _phase[slot] = _random.nextDouble() * math.pi * 2;
    _cell[slot] = _random.nextInt(1 << 20);
    _grow[slot] = 0;
    return slot;
  }

  /// A burst of [n] particles at [at], flying out within [spread] radians around [angle].
  void _burst(ui.Offset at, int n, double angle, double spread,
      (double, double) speed, (double, double) size, double life) {
    for (var i = 0; i < n; i++) {
      final slot = _slot();
      if (slot < 0) return;
      final a = angle + (_random.nextDouble() * 2 - 1) * spread;
      final v = reduceMotion
          ? 0.0
          : (speed.$1 + _random.nextDouble() * (speed.$2 - speed.$1)) *
              mood.speed;
      _x[slot] = at.dx;
      _y[slot] = at.dy;
      _vx[slot] = math.cos(a) * v;
      _vy[slot] = math.sin(a) * v;
      _size[slot] = size.$1 + _random.nextDouble() * (size.$2 - size.$1);
      _life[slot] = life * (0.7 + _random.nextDouble() * 0.6);
    }
  }

  @override
  void update(double dt) {
    _clock += dt;
    final s = strength.value;
    switch (kind) {
      case DirectedKind.magic:
        if (reduceMotion) {
          if (!_burstDone) {
            _burstDone = true;
            _burst(_end, 10, 0, math.pi, (0, 0), (20, 40), 1.6);
          }
        } else if (_clock < _spawnSeconds) {
          _spawnDebt += dt * (30 + 50 * s) * mood.speed;
          while (_spawnDebt >= 1) {
            _spawnDebt -= 1;
            final slot = _slot();
            if (slot < 0) break;
            _onPath[slot] = 1;
            _t[slot] = 0;
            _speed[slot] = (0.7 + _random.nextDouble() * 0.5) * mood.speed;
            _size[slot] = 16 + _random.nextDouble() * (18 + 20 * s);
            _life[slot] = 99;
          }
        }
      case DirectedKind.impact:
        if (!_burstDone) {
          _burstDone = true;
          final n = reduceMotion ? 6 : (14 + 26 * s).round();
          _burst(from, n, directionDeg * math.pi / 180, 0.7, (260, 640),
              (14, 26 + 18 * s), 0.8);
          // A paper star flash where it hit.
          final slot = _slot();
          if (slot >= 0) {
            _x[slot] = from.dx;
            _y[slot] = from.dy;
            _vx[slot] = _vy[slot] = 0;
            _size[slot] = 70 + 50 * s;
            _life[slot] = 0.35;
            _cell[slot] =
                0; // the first shape, a star, in the first (palest) colour
            _spin[slot] = 0;
            _grow[slot] = 1.4;
          }
        }
      case DirectedKind.smoke:
        if (_clock < _spawnSeconds && !(reduceMotion && _burstDone)) {
          if (reduceMotion) {
            _burstDone = true;
            _burst(from - const ui.Offset(0, 60), 4, -math.pi / 2, 0.6, (0, 0),
                (60, 110), 3);
          } else {
            _spawnDebt += dt * (5 + 7 * s) * mood.speed;
            while (_spawnDebt >= 1) {
              _spawnDebt -= 1;
              final slot = _slot();
              if (slot < 0) break;
              final drift = directionDeg * math.pi / 180;
              _x[slot] = from.dx + (_random.nextDouble() * 2 - 1) * 14;
              _y[slot] = from.dy;
              _vx[slot] =
                  math.cos(drift) * 40 + (_random.nextDouble() * 2 - 1) * 10;
              _vy[slot] = -70 - _random.nextDouble() * 40;
              _size[slot] = 36 + _random.nextDouble() * 20;
              _grow[slot] = 1.2 + 0.6 * s;
              _life[slot] = 2.6 + _random.nextDouble() * 1.2;
              _spin[slot] = (_random.nextDouble() * 2 - 1) * 0.4;
            }
          }
        }
    }

    var died = 0;
    for (var i = 0; i < _max; i++) {
      if (!_alive[i]) continue;
      _age[i] += dt;
      if (_onPath[i] == 1) {
        _t[i] += dt * _speed[i] / 1.1;
        final p = _pathAt(math.min(1, _t[i]));
        final wiggle = math.sin(_phase[i] + _clock * 9) * 10;
        _x[i] = p.dx + wiggle;
        _y[i] = p.dy + math.cos(_phase[i] + _clock * 7) * 8;
        if (_t[i] >= 1) {
          _alive[i] = false;
          died++;
          if (!_arrived) {
            _arrived = true;
            // A small burst where the magic arrives.
            _burst(_end, (10 + 14 * s).round(), 0, math.pi, (80, 220), (14, 30),
                0.9);
          }
        }
        continue;
      }
      if (kind == DirectedKind.impact) {
        // Drag and a little gravity.
        _vx[i] *= math.pow(0.04, dt).toDouble();
        _vy[i] = _vy[i] * math.pow(0.04, dt).toDouble() + 300 * dt;
      }
      _x[i] += _vx[i] * dt;
      _y[i] += _vy[i] * dt;
      _angle[i] += _spin[i] * dt;
      if (_age[i] >= _life[i]) {
        _alive[i] = false;
        died++;
      }
    }
    budget.give(died);
    final done = _clock > _spawnSeconds + 0.2 && alive == 0;
    if (done) {
      removeFromParent();
      return;
    }
    if (style == EffectStyle.paper && !reduceMotion) {
      _stepClock += dt;
      if (_stepClock < 1 / 12 && _drawn > 0) return;
      _stepClock %= 1 / 12;
    }
    _rebuild();
  }

  void _rebuild() {
    final cell = _atlas.cellSize;
    var n = 0;
    for (var i = 0; i < _max; i++) {
      if (!_alive[i]) continue;
      final shape = _shapes[_cell[i] % _shapes.length];
      final r = _atlas.cell(shape, _cell[i] ~/ 7, _cell[i] ~/ 3);
      final life = _life[i];
      final age = _age[i];
      var size = _size[i];
      var alpha = 1.0;
      if (_onPath[i] == 1) {
        size *= 0.8 + 0.25 * math.sin(_phase[i] + _clock * 2 * math.pi * 2.5);
        alpha = math.min(1, _t[i] * 6);
      } else {
        final x = (age / life).clamp(0.0, 1.0);
        size *= 1 + _grow[i] * x;
        alpha = kind == DirectedKind.smoke
            ? 0.75 * math.min(1, age / 0.4) * (1 - x)
            : math.min(1, (1 - x) * 2.5);
      }
      final scale = size / cell;
      final angle = _angle[i];
      final scos = scale * math.cos(angle), ssin = scale * math.sin(angle);
      final o = n * 4;
      _transforms
        ..[o] = scos
        ..[o + 1] = ssin
        ..[o + 2] = _x[i] - scos * cell / 2 + ssin * cell / 2
        ..[o + 3] = _y[i] - ssin * cell / 2 - scos * cell / 2;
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
