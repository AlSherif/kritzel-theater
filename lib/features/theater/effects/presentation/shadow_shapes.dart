// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import 'shadow_silhouette.dart';
import 'stage_geometry.dart';

// The looming and passing shadows (plan shadows, T5): a role's silhouette or a paper-cut shape,
// big on the backdrop or sweeping across the stage. Both draw a baked [ShadowSilhouette] with one
// matrix per frame and own it.

/// The paper-cut shapes a looming or passing shadow may take (Decision 10: named, so a
/// family's drawn figure can stand in for one later).
const passingShapes = {'bird', 'wings', 'cloud', 'blob'};

/// The size (stage units, width × height) a shape is drawn at before its scale.
ui.Size shapeSize(String shape) => switch (shape) {
      'bird' => const ui.Size(220, 90),
      'wings' => const ui.Size(260, 120),
      'cloud' => const ui.Size(520, 200),
      _ => const ui.Size(260, 200),
    };

/// The paper-cut path of [shape] (`bird`, `wings`, `cloud`; anything else a `blob`) in its
/// [shapeSize] box.
ui.Path shapePath(String shape) {
  final size = shapeSize(shape);
  final w = size.width, h = size.height;
  switch (shape) {
    case 'bird':
      // A gull: two arched wings meeting at a small body.
      return ui.Path()
        ..moveTo(0, h * 0.35)
        ..quadraticBezierTo(w * 0.22, h * 0.02, w * 0.46, h * 0.55)
        ..quadraticBezierTo(w * 0.5, h * 0.8, w * 0.54, h * 0.55)
        ..quadraticBezierTo(w * 0.78, h * 0.02, w, h * 0.35)
        ..quadraticBezierTo(w * 0.74, h * 0.5, w * 0.55, h * 0.98)
        ..lineTo(w * 0.45, h * 0.98)
        ..quadraticBezierTo(w * 0.26, h * 0.5, 0, h * 0.35)
        ..close();
    case 'wings':
      // A bat: scalloped wings and a round body.
      final path = ui.Path()
        ..moveTo(0, h * 0.2)
        ..quadraticBezierTo(w * 0.25, h * 0.0, w * 0.42, h * 0.3)
        ..lineTo(w * 0.5, h * 0.15)
        ..lineTo(w * 0.58, h * 0.3)
        ..quadraticBezierTo(w * 0.75, h * 0.0, w, h * 0.2)
        ..quadraticBezierTo(w * 0.9, h * 0.75, w * 0.78, h * 0.55)
        ..quadraticBezierTo(w * 0.7, h * 0.85, w * 0.62, h * 0.6)
        ..quadraticBezierTo(w * 0.5, h * 1.0, w * 0.38, h * 0.6)
        ..quadraticBezierTo(w * 0.3, h * 0.85, w * 0.22, h * 0.55)
        ..quadraticBezierTo(w * 0.1, h * 0.75, 0, h * 0.2)
        ..close();
      return path;
    case 'cloud':
      return ui.Path()
        ..addOval(ui.Rect.fromLTWH(0, h * 0.35, w * 0.4, h * 0.6))
        ..addOval(ui.Rect.fromLTWH(w * 0.2, 0, w * 0.4, h * 0.85))
        ..addOval(ui.Rect.fromLTWH(w * 0.45, h * 0.1, w * 0.35, h * 0.75))
        ..addOval(ui.Rect.fromLTWH(w * 0.62, h * 0.38, w * 0.38, h * 0.58))
        ..addRect(ui.Rect.fromLTWH(w * 0.15, h * 0.55, w * 0.7, h * 0.4));
    default:
      return ui.Path()
        ..moveTo(w * 0.5, 0)
        ..cubicTo(w * 0.95, 0, w, h * 0.45, w * 0.92, h * 0.7)
        ..cubicTo(w * 0.85, h, w * 0.2, h * 1.02, w * 0.08, h * 0.72)
        ..cubicTo(0, h * 0.45, w * 0.1, 0, w * 0.5, 0)
        ..close();
  }
}

/// Where a looming shadow stands now: its feet ([x], [y]), its drawn size ([width], [height])
/// and its mirror (−1 mirrored).
typedef LoomingAt = ({
  double x,
  double y,
  double width,
  double height,
  double mirror
});

/// A big silhouette on the backdrop (`shadow:looming`): it grows in over [growSeconds] and
/// sways a little ([sway] at [swayHz]), until [stop] fades it out over [fadeSeconds]; under
/// [reduceMotion] it only fades in and out. Its feet follow [at].
class LoomingShadow extends Component {
  LoomingShadow({
    required this.silhouette,
    required this.at,
    required this.alpha,
    this.reduceMotion = false,
    super.priority = -1,
  });

  final ShadowSilhouette silhouette;
  final LoomingAt Function() at;
  final double alpha;
  final bool reduceMotion;

  static const double growSeconds = 1.2;
  static const double fadeSeconds = 0.8;
  static const double sway = 0.02;
  static const double swayHz = 0.3;

  double _clock = 0;
  double _out = 0;
  bool _stopping = false;

  /// Whether it is fading out.
  bool get stopping => _stopping;

  /// How far it has come in now (0..1).
  double get level {
    final inLevel = math.min(1.0, _clock / growSeconds);
    final outLevel = _stopping ? math.max(0.0, 1 - _out / fadeSeconds) : 1.0;
    return inLevel * outLevel;
  }

  /// Its scale now (grown in; 1 under reduced motion).
  double get growth => reduceMotion
      ? 1
      : 0.6 + 0.4 * _easeOut(math.min(1.0, _clock / growSeconds));

  /// Fades it out, then it goes (once).
  void stop() {
    if (_stopping) return;
    _stopping = true;
    if (!isMounted) {
      silhouette.dispose();
    }
  }

  @override
  void update(double dt) {
    _clock += dt;
    if (_stopping) {
      _out += dt;
      if (_out >= fadeSeconds) removeFromParent();
    }
  }

  @override
  void render(ui.Canvas canvas) {
    final now = at();
    final swayed =
        reduceMotion ? 1.0 : 1 + sway * math.sin(2 * math.pi * swayHz * _clock);
    final w = now.width * growth * swayed, h = now.height * growth;
    final left = now.x - now.mirror * w / 2;
    silhouette.draw(canvas,
        a: now.mirror * w,
        b: 0,
        c: left,
        d: 0,
        e: h,
        f: now.y - h,
        alpha: alpha * level);
  }

  @override
  void onRemove() {
    silhouette.dispose();
    super.onRemove();
  }
}

/// A shadow sweeping across the stage (`shadow:passing`): from [fromLeft]'s side to the other
/// over [seconds] at [y] (its middle, stage units), [size] big; a bird or wings [flap]; under
/// [reduceMotion] it stands still in the middle, fading in and out. It goes by itself.
class PassingShadow extends Component {
  PassingShadow({
    required this.silhouette,
    required this.size,
    required this.y,
    required this.seconds,
    required this.alpha,
    this.fromLeft = true,
    this.flap = false,
    this.reduceMotion = false,
    super.priority = 1,
  });

  final ShadowSilhouette silhouette;
  final ui.Size size;
  final double y;
  final double seconds;
  final double alpha;
  final bool fromLeft;
  final bool flap;
  final bool reduceMotion;

  static const double flapHz = 3;

  double _clock = 0;

  /// How far across it is (0..1).
  double get progress => seconds <= 0 ? 1 : math.min(1.0, _clock / seconds);

  /// Its middle's x now (stage units).
  double get x {
    if (reduceMotion) return StageGeometry.width / 2;
    final from = -size.width / 2, to = StageGeometry.width + size.width / 2;
    final t = fromLeft ? progress : 1 - progress;
    return from + (to - from) * t;
  }

  /// Its vertical scale now (a flap; 1 for other shapes and under reduced motion).
  double get flapScale => !flap || reduceMotion
      ? 1
      : 0.85 + 0.15 * math.cos(2 * math.pi * flapHz * _clock);

  /// Its alpha now: still under reduced motion it fades in and out over its length.
  double get shownAlpha => reduceMotion
      ? alpha * math.sin(math.pi * progress)
      : alpha * math.min(1.0, math.min(progress, 1 - progress) * 8);

  @override
  void update(double dt) {
    _clock += dt;
    if (_clock >= seconds) removeFromParent();
  }

  @override
  void render(ui.Canvas canvas) {
    final w = size.width * (fromLeft ? 1 : -1);
    final h = size.height * flapScale;
    silhouette.draw(canvas,
        a: w, b: 0, c: x - w / 2, d: 0, e: h, f: y - h / 2, alpha: shownAlpha);
  }

  @override
  void onRemove() {
    silhouette.dispose();
    super.onRemove();
  }
}

double _easeOut(double t) => 1 - (1 - t) * (1 - t);
