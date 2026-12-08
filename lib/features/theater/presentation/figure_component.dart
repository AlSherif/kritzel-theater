// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flutter/animation.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

import 'stage_geometry.dart';

/// A role on stage: a paper puppet standing on its foot line.
///
/// Its position is the foot point (bottom-center of the figure) in stage units; its scale is the
/// figure's size factor (1.0 = [StageGeometry.figureHeight]), so scaling keeps the feet on the
/// line. Inside, a hop layer lifts the figure (walk bob, bounce) and a turn layer at the figure's
/// center rotates it (wiggle, spin) and mirrors it (facing). Every motion runs on the game clock
/// and its Future completes when the motion has ended; the end state is set exactly.
class FigureComponent extends PositionComponent {
  FigureComponent({
    required this.role,
    required Facing facing,
    required Vector2 art,
    required PositionComponent artComponent,
    super.position,
  })  : _facing = facing,
        artSize = art.clone(),
        super(anchor: Anchor.topLeft) {
    _turn = PositionComponent(
      position: Vector2(0, -artSize.y / 2),
      scale: Vector2(_facingSign(facing), 1),
      children: [
        artComponent
          ..anchor = Anchor.center
          ..position = Vector2.zero()
          ..size = artSize,
      ],
    );
    _hop = PositionComponent(children: [_turn]);
    add(_hop);
  }

  final RoleId role;

  /// Size of the figure at scale 1.0 (stage units).
  final Vector2 artSize;

  late final PositionComponent _hop;
  late final PositionComponent _turn;

  Facing _facing;
  Facing get facing => _facing;

  /// The size factor (1.0 = base size), kept until the next scale step.
  double get sizeFactor => scale.y;

  /// The figure's lift above its foot line (stage units, ≥ 0 while in the air).
  double get lift => -_hop.position.y * sizeFactor;

  /// The figure's rotation about its center (radians).
  double get turnAngle => _turn.angle;

  /// Horizontal mirror factor of the turn layer: 1 facing right, -1 facing left, between while
  /// flipping.
  double get mirror => _turn.scale.x;

  /// Width of the figure at its current size (stage units).
  double get currentWidth => artSize.x * sizeFactor;

  final Set<Completer<void>> _pending = {};
  double? _walkClock;

  /// Steps per second of the walk bob, and its height (stage units).
  static const double _walkStepsPerSecond = 2.5;
  static const double _walkBob = StageGeometry.height * 0.02;

  /// Walks to [target] (foot point) in [duration], with a puppet bob; faces the walking
  /// direction if x changes.
  Future<void> walkTo(Vector2 target, Duration duration) {
    if (target.x > position.x) _setFacing(Facing.right);
    if (target.x < position.x) _setFacing(Facing.left);
    _walkClock = 0;
    return _run(
      duration,
      () => MoveEffect.to(target, _controller(duration, Curves.easeInOut)),
      this,
      () {
        position.setFrom(target);
        _walkClock = null;
        _hop.position.y = 0;
      },
    );
  }

  /// Jumps [times] times, [StageGeometry.bounceHeight] high, in [duration].
  Future<void> bounce(int times, Duration duration) {
    final jumps = math.max(1, times);
    final half = _seconds(duration) / (2 * jumps);
    return _run(
      duration,
      // The hop layer sits inside the scaled figure: divide, so the jump height is in stage units.
      () => MoveEffect.by(
        Vector2(0, -StageGeometry.bounceHeight / sizeFactor),
        EffectController(
          duration: half,
          reverseDuration: half,
          curve: Curves.easeOut,
          reverseCurve: Curves.easeIn,
          repeatCount: jumps,
        ),
      ),
      _hop,
      () => _hop.position.y = 0,
    );
  }

  /// Rotates back and forth by ±8° in [duration] (about three swings per second).
  Future<void> wiggle(Duration duration) {
    final swings = math.max(1, (_seconds(duration) * 3).round());
    return _run(
      duration,
      () => RotateEffect.by(
        8 * math.pi / 180,
        RepeatedEffectController(
          ZigzagEffectController(period: _seconds(duration) / swings),
          swings,
        ),
      ),
      _turn,
      () => _turn.angle = 0,
    );
  }

  /// Spins [turns] full turns about the figure's center in [duration].
  Future<void> spin(int turns, Duration duration) => _run(
        duration,
        () => RotateEffect.by(2 * math.pi * math.max(1, turns),
            _controller(duration, Curves.easeInOut)),
        _turn,
        () => _turn.angle = 0,
      );

  /// Turns to face the other way: the mirror factor runs through 0 in [duration].
  Future<void> flip(Duration duration) {
    final target = _facing == Facing.right ? Facing.left : Facing.right;
    final half = _seconds(duration) / 2;
    return _run(
      duration,
      () => SequenceEffect([
        ScaleEffect.to(Vector2(0, 1), EffectController(duration: half)),
        ScaleEffect.to(
            Vector2(_facingSign(target), 1), EffectController(duration: half)),
      ]),
      _turn,
      () => _setFacing(target),
    );
  }

  /// Changes the size to [factor] × the base size in [duration].
  Future<void> scaleTo(double factor, Duration duration) => _run(
        duration,
        () => ScaleEffect.to(
            Vector2.all(factor), _controller(duration, Curves.easeInOut)),
        this,
        () => scale.setValues(factor, factor),
      );

  @override
  void update(double dt) {
    super.update(dt);
    final clock = _walkClock;
    if (clock != null) {
      final next = clock + dt;
      _walkClock = next;
      _hop.position.y =
          -(math.sin(next * math.pi * _walkStepsPerSecond)).abs() *
              _walkBob /
              sizeFactor;
    }
  }

  @override
  void onRemove() {
    // A figure removed mid-motion (scene change, end of the show) ends its motions.
    for (final pending in _pending.toList()) {
      pending.complete();
    }
    _pending.clear();
    super.onRemove();
  }

  /// Turns to [facing] at once (a carried-over role at the start of a pan).
  void face(Facing facing) => _setFacing(facing);

  void _setFacing(Facing facing) {
    _facing = facing;
    _turn.scale.x = _facingSign(facing);
  }

  /// Runs the effect made by [effect] on [target]; [finish] sets the exact end state. A zero
  /// duration finishes at once.
  Future<void> _run(Duration duration, Effect Function() effect,
      Component target, void Function() finish) {
    if (duration <= Duration.zero) {
      finish();
      return Future.value();
    }
    final done = Completer<void>();
    _pending.add(done);
    target.add(effect()
      ..onComplete = () {
        finish();
        if (_pending.remove(done)) done.complete();
      });
    return done.future;
  }

  static EffectController _controller(Duration duration, Curve curve) =>
      EffectController(duration: _seconds(duration), curve: curve);

  static double _seconds(Duration duration) =>
      duration.inMicroseconds / Duration.microsecondsPerSecond;

  static double _facingSign(Facing facing) => facing == Facing.left ? -1 : 1;
}
