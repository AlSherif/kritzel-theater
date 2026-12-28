// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/animation.dart';

import 'stage_geometry.dart';
import '../domain/effect_look.dart';
import '../domain/effect_rules.dart' show FigureHeightLimits;

/// The easing of a figure effect's moves in [mood].
Curve moodCurve(EffectMood mood) => switch (mood) {
      EffectMood.calm => Curves.easeInOutSine,
      EffectMood.cheerful => Curves.easeOutCubic,
      EffectMood.exciting => Curves.easeOutBack,
      EffectMood.spookyButKind => Curves.easeInOutCubic,
    };

/// A figure's pose relative to rest: rotation (radians, clockwise) about [pivot], scale, and an
/// offset (stage units). [pivot] is relative to the feet, in the figure's own units.
typedef FigurePose = ({
  double angle,
  double sx,
  double sy,
  double dx,
  double dy,
  Vector2 pivot,
});

final FigurePose _rest =
    (angle: 0, sx: 1, sy: 1, dx: 0, dy: 0, pivot: Vector2.zero());

/// The layer figure effects move (plan effects-spike, Decision 1): it sits between a figure's
/// foot point and its art, with its origin at the feet, so a bow, a squash or a fall over turns
/// and scales about the feet (a spin about the middle). The format change puts it into
/// `FigureComponent`'s chain; the effects lab wraps a sprite in it.
///
/// One effect at a time: a new one first ends the running one (its end pose, or rest). The
/// one-shot kinds return to rest; [EffectKind.keepsPose] kinds keep their end pose until
/// [reset] or the next effect, which blends from that pose (a shake after a fall gets the figure
/// up first) instead of jumping. Under [reduceMotion] the one-shots don't move (their Future completes at once) and
/// the lasting ones take their end pose in 0.2 s without overshoot.
class FigureEffectLayer extends PositionComponent {
  FigureEffectLayer(
      {required this.artSize,
      double Function()? sizeFactor,
      super.position,
      super.children})
      : _sizeFactor = sizeFactor ?? _atBase;

  /// Size of the art at rest (stage units), its feet at the layer's origin.
  final Vector2 artSize;

  /// The figure's size now (1 = its base height, [StageGeometry.figureHeight]): a grow or a
  /// shrink keeps it within [FigureHeightLimits] (plan figure-balancing).
  final double Function() _sizeFactor;

  static double _atBase() => 1;

  bool reduceMotion = false;

  EffectLook? _look;
  double _t = 0;
  double _seconds = 1;
  FigurePose _from = _rest;
  bool _fromRest = true;
  FigurePose _pose = _rest;
  Completer<void>? _done;
  final Vector2 _base = Vector2.zero();
  var _baseSet = false;
  EffectLook? _kept;
  EffectLook? _toHold;

  /// The last effect whose end pose the figure keeps (or is taking); null at rest or after a
  /// one-shot. A figure that replaces this one holds it too ([hold]).
  EffectLook? get kept => _kept;

  /// The pose now (rest = no effect).
  FigurePose get pose => _pose;

  /// The kind playing; null = none.
  EffectKind? get playing => _look?.kind;

  /// Whether the figure is at rest.
  bool get atRest =>
      _pose.angle == 0 &&
      _pose.sx == 1 &&
      _pose.sy == 1 &&
      _pose.dx == 0 &&
      _pose.dy == 0;

  /// How long [look] plays at its pace (seconds).
  static double secondsOf(EffectLook look) {
    final own = switch (look.kind) {
      EffectKind.bow => 1.3,
      EffectKind.stretch => 1.1,
      EffectKind.squash => 1.5,
      EffectKind.tilt => 0.6,
      EffectKind.shake => 0.8,
      EffectKind.wobble => 1.3,
      EffectKind.hop => 0.75,
      EffectKind.fallOver => 0.9,
      EffectKind.grow || EffectKind.shrink => 0.8,
      EffectKind.spin => 1.0,
      EffectKind.float => 2.4,
      _ => 1.0,
    };
    final asked = look.duration;
    return (asked == null ? own : asked.inMicroseconds / 1e6) / look.pace;
  }

  @override
  void onMount() {
    super.onMount();
    if (!_baseSet) {
      _base.setFrom(position);
      _baseSet = true;
    }
    if (_toHold case final look?) {
      _toHold = null;
      hold(look);
    }
  }

  /// Takes the end pose of the keeping effect [look] at once (a transformed figure keeps the
  /// pose of the one it replaces), at this layer's own size; applied on mount if not mounted.
  void hold(EffectLook look) {
    if (!look.kind.keepsPose) return;
    if (!_baseSet) {
      _toHold = look;
      return;
    }
    _finish();
    _look = null;
    _kept = look;
    _apply(_poseAt(look, 1));
  }

  /// Plays [look] (a figure kind); completes when it has ended.
  Future<void> play(EffectLook look) {
    if (!look.kind.isFigure) {
      throw ArgumentError.value(look.kind, 'look', 'is not a figure effect');
    }
    _finish();
    _kept = look.kind.keepsPose ? look : null;
    if (reduceMotion && !look.kind.keepsPose) return Future.value();
    _look = look;
    _from = _pose;
    _fromRest = atRest;
    _t = 0;
    _seconds = reduceMotion ? 0.2 : secondsOf(look);
    return (_done = Completer<void>()).future;
  }

  /// Back to rest (a fallen figure gets up) in [seconds].
  Future<void> reset({double seconds = 0.4}) {
    _finish();
    _kept = null;
    _toHold = null;
    if (atRest) return Future.value();
    _look = null;
    _from = _pose;
    _t = 0;
    _seconds = math.max(0.001, seconds);
    return (_done = Completer<void>()).future;
  }

  /// Ends the running effect at its end pose (or rest).
  void _finish() {
    final done = _done;
    if (done == null) return;
    _done = null;
    final look = _look;
    _apply(look == null || !look.kind.keepsPose ? _rest : _poseAt(look, 1));
    _look = null;
    done.complete();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_done == null) return;
    _t = math.min(1, _t + dt / _seconds);
    final look = _look;
    if (look == null) {
      _apply(_lerp(_from, _rest, Curves.easeInOut.transform(_t)));
    } else if (reduceMotion) {
      _apply(_lerp(_from, _poseAt(look, 1), _t));
    } else {
      final target = _poseAt(look, _t);
      // An effect that starts away from rest (a tilt after a tilt, a shake after a fall) blends
      // from where the figure stands over its first quarter instead of jumping.
      _apply(look.kind.keepsPose || !_fromRest
          ? _lerp(_from, target, math.min(1, _t * 4))
          : target);
    }
    if (_t >= 1) _finish();
  }

  @override
  void onRemove() {
    _finish();
    super.onRemove();
  }

  static FigurePose _lerp(FigurePose a, FigurePose b, double t) {
    double l(double x, double y) => x + (y - x) * t;
    return (
      angle: l(a.angle, b.angle),
      sx: l(a.sx, b.sx),
      sy: l(a.sy, b.sy),
      dx: l(a.dx, b.dx),
      dy: l(a.dy, b.dy),
      pivot: b.pivot.clone()
        ..scale(t)
        ..add(a.pivot.clone()..scale(1 - t)),
    );
  }

  void _apply(FigurePose pose) {
    _pose = pose;
    angle = pose.angle;
    scale.setValues(pose.sx, pose.sy);
    // Keep the pivot where it stands at rest: position = base + p - R·S·p.
    final p = pose.pivot;
    final sx = p.x * pose.sx, sy = p.y * pose.sy;
    final c = math.cos(pose.angle), s = math.sin(pose.angle);
    position.setValues(
      _base.x + p.x - (c * sx - s * sy) + pose.dx,
      _base.y + p.y - (s * sx + c * sy) + pose.dy,
    );
  }

  /// Rises 0 → 1 over [up], holds, falls back over the last [down] of t.
  static double _bump(double t, double up, double down, Curve curve) {
    if (t < up) return curve.transform(t / up);
    if (t > 1 - down) {
      return 1 - Curves.easeInOut.transform((t - 1 + down) / down);
    }
    return 1;
  }

  /// A spring settling: 0 at t = 0 and 1, swinging [overshoot] past the target in between.
  static double _settle(double t, double overshoot) =>
      overshoot * math.sin(t * math.pi * 3) * (1 - t);

  /// The pose of [look] at [t] (0..1).
  FigurePose _poseAt(EffectLook look, double t) {
    final a = 0.4 + 0.6 * look.intensity;
    final o = look.mood.overshoot;
    final curve = moodCurve(look.mood);
    final dir = look.directionDeg;
    // Right unless the direction points left (between 90 and 270 degrees).
    final side = dir == null || math.cos(dir * math.pi / 180) >= 0 ? 1.0 : -1.0;
    final feet = Vector2.zero();
    switch (look.kind) {
      case EffectKind.bow:
        final b = _bump(t, 0.35, 0.4, curve);
        return (
          angle: side * 0.45 * a * b,
          sx: 1,
          sy: 1 - 0.06 * b,
          dx: 0,
          dy: 0,
          pivot: feet,
        );
      case EffectKind.stretch:
        final b = _bump(t, 0.4, 0.45, curve) +
            (t > 0.55 ? _settle((t - 0.55) / 0.45, o) : 0);
        final sy = 1 + 0.35 * a * b;
        return (
          angle: 0,
          sx: 1 / math.sqrt(sy),
          sy: sy,
          dx: 0,
          dy: 0,
          pivot: feet
        );
      case EffectKind.squash:
        // Pressed flat fast, held, then popping back with a spring.
        final double b = t < 0.12
            ? Curves.easeIn.transform(t / 0.12)
            : t < 0.65
                ? 1
                : 1 - Curves.elasticOut.transform((t - 0.65) / 0.35);
        final sy = 1 - 0.6 * a * b;
        return (
          angle: 0,
          sx: 1 + 0.45 * a * b,
          sy: sy,
          dx: 0,
          dy: 0,
          pivot: feet
        );
      case EffectKind.tilt:
        final b = curve.transform(t);
        return (
          angle: side * 0.28 * a * b,
          sx: 1,
          sy: 1,
          dx: 0,
          dy: 0,
          pivot: feet
        );
      case EffectKind.shake:
        final d = 14 * a * math.sin(t * math.pi * 2 * 7) * (1 - t);
        return (angle: 0, sx: 1, sy: 1, dx: d, dy: 0, pivot: feet);
      case EffectKind.wobble:
        final w = math.sin(t * math.pi * 2 * 3) * (1 - t);
        final sx = 1 + 0.1 * a * w;
        return (
          angle: 0.12 * a * w,
          sx: sx,
          sy: 1 / sx,
          dx: 0,
          dy: 0,
          pivot: feet,
        );
      case EffectKind.hop:
        // Crouch, jump, land with a squash.
        final height = StageGeometry.height * 0.12 * a;
        if (t < 0.2) {
          final c = math.sin(t / 0.2 * math.pi);
          return (
            angle: 0,
            sx: 1 + 0.12 * c,
            sy: 1 - 0.15 * c,
            dx: 0,
            dy: 0,
            pivot: feet
          );
        }
        if (t < 0.8) {
          final u = (t - 0.2) / 0.6;
          return (
            angle: 0,
            sx: 0.95,
            sy: 1.06,
            dx: 0,
            dy: -height * math.sin(u * math.pi),
            pivot: feet,
          );
        }
        final c = math.sin((t - 0.8) / 0.2 * math.pi);
        return (
          angle: 0,
          sx: 1 + 0.1 * c,
          sy: 1 - 0.12 * c,
          dx: 0,
          dy: 0,
          pivot: feet
        );
      case EffectKind.fallOver:
        // A tall figure tips about the foot edge on the falling side onto its side; a wide one
        // (an animal drawn from the side already lies along the ground) rolls onto its back
        // about its middle. A small bounce at the end.
        final fall = Curves.easeIn.transform(math.min(1, t / 0.75));
        final bounce =
            t > 0.75 ? math.sin((t - 0.75) / 0.25 * math.pi) * 0.08 : 0.0;
        final wide = artSize.x > artSize.y * 1.1;
        return (
          angle: side * ((wide ? math.pi : math.pi / 2) * fall - bounce),
          sx: 1,
          sy: 1,
          dx: 0,
          dy: 0,
          pivot: wide
              ? Vector2(0, -artSize.y / 2)
              : Vector2(side * artSize.x / 2, 0),
        );
      case EffectKind.grow || EffectKind.shrink:
        final (:low, :high) = FigureHeightLimits.effectRange(
            sizeFactor: _sizeFactor(),
            baseShare: StageGeometry.figureHeight / StageGeometry.height);
        final to = (look.kind == EffectKind.grow ? 1 + 0.5 * a : 1 - 0.4 * a)
            .clamp(low, high);
        final g = (1 + (to - 1) * (curve.transform(t) + _settle(t, o)))
            .clamp(low, high)
            .toDouble();
        return (angle: 0, sx: g, sy: g, dx: 0, dy: 0, pivot: feet);
      case EffectKind.spin:
        return (
          angle: 2 * math.pi * curve.transform(t).clamp(0.0, 1.0),
          sx: 1,
          sy: 1,
          dx: 0,
          dy: 0,
          pivot: Vector2(0, -artSize.y / 2),
        );
      case EffectKind.float:
        // Up a little over the first quarter, a slow bob, down again in the last quarter.
        final lift =
            StageGeometry.height * 0.06 * a * _bump(t, 0.25, 0.25, curve);
        final bob =
            math.sin(t * math.pi * 4) * StageGeometry.height * 0.012 * a;
        return (
          angle: 0.04 * side * math.sin(t * math.pi * 2),
          sx: 1,
          sy: 1,
          dx: 0,
          dy: -lift - bob * (t > 0.25 && t < 0.75 ? 1 : 0),
          pivot: feet,
        );
      default:
        return _rest;
    }
  }
}
