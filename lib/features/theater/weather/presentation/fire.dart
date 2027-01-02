// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../../effects/effects.dart';
import '../domain/fire.dart';
import '../domain/material_recipes.dart';
import '../domain/weather_recipes.dart';
import 'lit_field.dart';
import 'lit_particles.dart';
import 'stage_effects.dart';

/// Which form a [Fire] has.
enum _Form { flames, breath, burst }

/// Fire on the stage as light (plan effect-looks, T3), in three forms made of the part's lit
/// particles: [Fire.flames] burn at a place that may move until they are stopped, with embers
/// and smoke when asked for; [Fire.breath] flies from a figure and lands in sparks;
/// [Fire.burst] is a ball of flame with sparks and smoke. Every form has a soft bloom where the
/// detail level blurs glows. [glow] is the light it gives now: the host lights the stage with it.
///
/// The tongues, embers, sparks and puffs come out of the stage's shared budget. Under reduced
/// motion the tongues stand still and fade.
class Fire extends PositionComponent implements LitField {
  Fire._(this.effects, this._form,
      {required FireSize size,
      required this.place,
      ui.Offset? to,
      int seed = 0})
      : _to = to,
        _size = size,
        _random = math.Random(seed),
        super(position: Vector2.zero());

  /// Flames at [place] (their base is its bottom edge, stage units; read every frame, null:
  /// none now, the figure is off stage) of [size]; [figure] when the place is a figure's box,
  /// which they cover; with extra [sparks] and [smoke] when asked for.
  factory Fire.flames(StageEffects effects,
      {required ui.Rect? Function() place,
      FireSize size = FireSize.normal,
      bool figure = false,
      bool sparks = false,
      bool smoke = false,
      int seed = 0}) {
    final fire =
        Fire._(effects, _Form.flames, size: size, place: place, seed: seed);
    fire
      .._onFigure = figure
      .._sparks = sparks
      .._smoke = smoke;
    return fire;
  }

  /// A breath of fire from [from] to [to].
  factory Fire.breath(StageEffects effects,
          {required ui.Offset from,
          required ui.Offset to,
          FireSize size = FireSize.normal,
          int seed = 0}) =>
      Fire._(effects, _Form.breath,
          size: size,
          place: () => ui.Rect.fromCenter(center: from, width: 8, height: 8),
          to: to,
          seed: seed);

  /// A ball of flame at [at] that blows outward and dies down.
  factory Fire.burst(StageEffects effects, ui.Offset at,
          {FireSize size = FireSize.normal, int seed = 0}) =>
      Fire._(effects, _Form.burst,
          size: size,
          place: () => ui.Rect.fromCenter(center: at, width: 60, height: 60),
          seed: seed);

  final StageEffects effects;

  /// Where it burns now.
  final ui.Rect? Function() place;
  final _Form _form;
  final FireSize _size;
  final ui.Offset? _to;
  final math.Random _random;
  bool _onFigure = false, _sparks = false, _smoke = false;

  final List<LitParticles> _fields = [];
  double _clock = 0, _shown = 0, _breeze = 1;
  bool _stopping = false, _landed = false, _smoked = false;
  ui.Rect? _at;

  static final ui.Rect _room = ui.Rect.fromLTWH(
      -200, -400, StageGeometry.width + 400, StageGeometry.height + 500);

  @override
  int get alive => _fields.fold(0, (a, f) => a + f.alive);

  @override
  bool get stopping => _stopping;

  @override
  void stop() {
    _stopping = true;
    for (final f in _fields) {
      f.stop();
    }
  }

  /// How high the flames burn now (stage units): on a figure by its height, else by its size.
  double _heightAt(ui.Rect at) => _onFigure
      ? (at.height * (0.55 + 0.45 * _size.scale)).clamp(70.0, 420.0)
      : flameHeight * _size.scale;

  double _widthAt(ui.Rect at) => _onFigure
      ? at.width * (0.45 + 0.25 * _size.scale).clamp(0.4, 0.9)
      : flameWidth * _size.scale;

  Future<void> _put(LitParticles field) async {
    _fields.add(field);
    // Stopped while it was still loading: what comes later ends too.
    if (_stopping) field.stop();
    await add(field);
  }

  @override
  Future<void> onLoad() async {
    _at = place();
    // A figure may be off stage now and come back: the flames wait for it.
    final at = _at ??
        const ui.Rect.fromLTWH(
            0, 0, StageGeometry.figureHeight * 0.7, StageGeometry.figureHeight);
    final still = effects.reduceMotion;
    switch (_form) {
      case _Form.flames:
        final height = _heightAt(at);
        // Behind the tongues: the smoke rises over them.
        if (_smoke) {
          await _put(_smokeAbove(height));
        }
        await _put(effects.lit(
          flameTongues(height, still: still),
          area: at,
          bounds: _room,
          emitter: _base,
          seed: _random.nextInt(1 << 20),
        ));
        final embers = (effects.detail.glints ? 8 : 0) + (_sparks ? 22 : 0);
        if (embers > 0 && !still) {
          await _put(effects.lit(
            LitRecipes.embers(count: embers, speed: height * 1.2),
            area: at,
            bounds: _room,
            emitter: () {
              final from = _base();
              return from == null
                  ? null
                  : (
                      at: from.at - ui.Offset(0, height * 0.35),
                      carried: ui.Offset.zero
                    );
            },
            seed: _random.nextInt(1 << 20),
          ));
        }
      case _Form.breath:
        final line = _to! - at.center;
        final tongues = FireBreath.tongues(line.distance, _size.scale);
        await _put(effects.lit(
          tongues,
          area: at,
          bounds: _room,
          directionDeg: line.direction * 180 / math.pi,
          // The last tongues still fly to the target.
          duration: FireBreath.ends + tongues.life.$2,
          emitter: () {
            if (_clock >= FireBreath.ends) return null;
            // Under reduced motion the tongues stand along the way.
            final k = still ? _random.nextDouble() : 0.0;
            return (at: at.center + line * k, carried: ui.Offset.zero);
          },
          seed: _random.nextInt(1 << 20),
        ));
      case _Form.burst:
        await _put(effects.lit(FireBurst.tongues(_size.scale),
            area: at, bounds: _room, seed: _random.nextInt(1 << 20)));
        await _put(effects.lit(
            MaterialRecipes.hotSparks(
                scale: 0.5 + 0.3 * _size.scale, spread: 360),
            area: at,
            from: at.center,
            bounds: _room,
            seed: _random.nextInt(1 << 20)));
    }
  }

  /// Where the next tongue starts: along the base, denser in the middle, leaning inward.
  ({ui.Offset at, ui.Offset carried})? _base() {
    final at = _at;
    if (at == null) return null;
    final half = _widthAt(at) / 2, height = _heightAt(at);
    final u = _random.nextDouble() + _random.nextDouble() - 1; // −1..1
    // Under reduced motion they stand all over the flames' shape.
    final up = effects.reduceMotion ? _random.nextDouble() * 0.7 : 0.0;
    return (
      at: ui.Offset(at.center.dx + u * half * (1 - up),
          at.bottom - height * up - (1 - u.abs()) * 4),
      carried: ui.Offset(-u * half * 0.9, 0),
    );
  }

  LitParticles _smokeAbove(double height) => effects.lit(
        MaterialRecipes.smoke(scale: _size.scale),
        area: _at ?? ui.Rect.zero,
        bounds: _room,
        tint: const [0xFF6E6A6A],
        emitter: () {
          final from = _base();
          return from == null
              ? null
              : (
                  at: from.at - ui.Offset(0, height * 0.75),
                  carried: ui.Offset.zero
                );
        },
        seed: _random.nextInt(1 << 20),
      );

  /// The light it gives now; null while its figure is off stage. The flames' [_breeze]
  /// is 1: the host flickers their light as it does every fire's.
  FireGlow? get glow {
    final at = _at;
    if (at == null) return null;
    switch (_form) {
      case _Form.flames:
        final height = _heightAt(at);
        return (
          x: at.center.dx,
          y: at.bottom - height * 0.45,
          radius: height * 1.9,
          strength: _shown,
        );
      case _Form.breath:
        final reach = effects.reduceMotion
            ? 0.6
            : (_clock / FireBreath.lands).clamp(0.0, 1.0) * 0.65;
        final mid = ui.Offset.lerp(at.center, _to!, reach)!;
        return (
          x: mid.dx,
          y: mid.dy,
          // Wide enough that its edge doesn't show as a disc against a night sky.
          radius: math.max(450, (_to - at.center).distance),
          strength: FireBreath.light(_clock),
        );
      case _Form.burst:
        return (
          x: at.center.dx,
          y: at.center.dy,
          radius: FireBurst.radius * _size.scale * 2.4,
          strength: FireBurst.light(_clock),
        );
    }
  }

  @override
  void update(double dt) {
    _clock += dt;
    _at = place();
    _shown = (_shown + (_stopping ? -dt / 0.35 : dt / 0.4)).clamp(0.0, 1.0);
    _breeze = effects.reduceMotion
        ? 1
        : 0.9 +
            0.07 * math.sin(_clock * 9.7) +
            0.05 * math.sin(_clock * 23.1 + 1);
    if (!_stopping) {
      if (_form == _Form.breath && !_landed && _clock >= FireBreath.lands) {
        _landed = true;
        // Thrown back from where it lands.
        final back = (_at!.center - _to!).direction * 180 / math.pi;
        _put(effects.lit(MaterialRecipes.hotSparks(scale: 0.7, spread: 150),
            area: ui.Rect.fromCenter(center: _to, width: 20, height: 20),
            bounds: _room,
            from: _to,
            directionDeg: back,
            seed: _random.nextInt(1 << 20)));
      }
      if (_form == _Form.burst && !_smoked && _clock >= FireBurst.grows) {
        _smoked = true;
        final scale = _size.scale * 1.3;
        _put(effects.lit(MaterialRecipes.smoke(scale: scale, burst: true),
            area: ui.Rect.fromCenter(
                center: _at!.center, width: 56 * scale, height: 20 * scale),
            bounds: _room,
            intensity: 0.8,
            tint: const [0xFF77716F],
            seed: _random.nextInt(1 << 20)));
      }
    }
    final expected = _stopping ||
        switch (_form) {
          _Form.flames => false,
          _Form.breath => _landed,
          _Form.burst => _smoked,
        };
    if (expected && _fields.every((f) => f.isRemoved)) removeFromParent();
  }

  @override
  void render(ui.Canvas canvas) {
    if (!effects.detail.blurredGlow) return;
    final g = glow;
    if (g == null || g.strength <= 0.01) return;
    final dark = effects.lightNow.darkness > LitBlend.glowDark;
    final centre = ui.Offset(g.x, g.y);
    final r = g.radius * (_form == _Form.burst ? 0.6 : 0.55) * _breeze;
    final a = g.strength * (dark ? 0.42 : 0.3);
    canvas.drawCircle(
        centre,
        r,
        ui.Paint()
          ..blendMode = dark ? ui.BlendMode.plus : ui.BlendMode.srcOver
          ..shader = ui.Gradient.radial(centre, r, [
            ui.Color.fromRGBO(255, 150, 50, a),
            ui.Color.fromRGBO(255, 130, 40, a * 0.4),
            const ui.Color.fromRGBO(255, 120, 40, 0),
          ], const [
            0,
            0.45,
            1
          ]));
  }
}
