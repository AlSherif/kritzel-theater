// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../domain/weather_recipes.dart';
import 'lit_field.dart';
import 'lit_particles.dart';
import 'stage_effects.dart';

/// The magic stream between two places as light (plan effect-looks, T2): a comet of glints that
/// runs from [from] along a curve bulging upward, leaves its glints hanging and bursts at [to].
/// Under reduced motion only the burst shows, standing still.
class MagicStream extends PositionComponent implements LitField {
  MagicStream(this.effects,
      {required this.from,
      required this.to,
      this.tint = const [],
      this.strength = 0.6,
      this.pace = 1,
      this.seed = 0})
      : super(position: Vector2.zero());

  final StageEffects effects;
  final ui.Offset from;
  final ui.Offset to;
  final List<int> tint;

  /// 0..1: how many glints fly.
  final double strength;

  /// How fast it flies (the story's mood).
  final double pace;
  final int seed;

  /// How long the comet's head takes, and how much later its last glint starts (seconds).
  static const double flight = 1.05, tail = 0.45;

  late final math.Random _random = math.Random(seed);
  LitParticles? _stream, _landing;
  double _clock = 0;
  bool _burst = false, _stopping = false;

  @override
  int get alive =>
      children.whereType<LitParticles>().fold(0, (a, c) => a + c.alive);

  @override
  bool get stopping => _stopping;

  @override
  void stop() {
    _stopping = true;
    for (final c in children.whereType<LitParticles>()) {
      c.stop();
    }
  }

  /// The curve at [t] (0..1).
  ui.Offset at(double t) {
    final lift = (to - from).distance * 0.35 + 40;
    final control = (from + to) / 2 - ui.Offset(0, lift);
    final u = 1 - t;
    return from * (u * u) + control * (2 * u * t) + to * (t * t);
  }

  @override
  Future<void> onLoad() async {
    if (effects.reduceMotion) return;
    await add(_stream = effects.lit(
      LitRecipe(
        kind: LitKind.risingStars,
        count: (50 + 50 * strength).round(),
        layers: const [LitLayer(share: 1)],
        speed: const (4, 46),
        spread: 360,
        gravity: 30,
        size: (9, 22 + 10 * strength),
        life: const (0.45, 1),
        blend: LitBlend.glow,
      ),
      area: ui.Rect.fromCenter(center: from, width: 1, height: 1),
      bounds: ui.Rect.fromPoints(from, to).inflate(600),
      tint: tint,
      duration: (flight + tail) / pace,
      pace: pace,
      emitter: () {
        // Most glints start at the head, the others along the tail behind it.
        final behind = _random.nextDouble();
        final t = (_clock - behind * behind * tail) / flight;
        if (t < 0 || t > 1) return null;
        final jitter = ui.Offset.fromDirection(
            _random.nextDouble() * 2 * math.pi, _random.nextDouble() * 12);
        return (at: at(t) + jitter, carried: ui.Offset.zero);
      },
      seed: seed,
    ));
  }

  @override
  void update(double dt) {
    _clock += dt * pace;
    if (!_burst && !_stopping && (effects.reduceMotion || _clock >= flight)) {
      _burst = true;
      add(_landing = effects.lit(
        LitRecipes.risingStars(
            count: (12 + 16 * strength).round(),
            size: 24,
            speed: 150,
            life: 0.9,
            spread: 360,
            gravity: 60,
            burst: true),
        area: ui.Rect.fromCenter(center: to, width: 30, height: 30),
        bounds: ui.Rect.fromCenter(center: to, width: 900, height: 900),
        tint: tint,
        pace: pace,
        seed: seed + 1,
      ));
    }
    final landed = _landing?.isRemoved ?? _stopping;
    if (landed && (_stream?.isRemoved ?? true)) {
      removeFromParent();
    }
  }
}
