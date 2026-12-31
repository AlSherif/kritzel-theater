// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../domain/stage_cloud.dart';

/// The drawn clouds of one view of the picture (plan drawn-clouds): what the weather
/// ([weather], read each frame) does to the clouds a family drew. The stage's backdrop view
/// mounts it over its drawing, inside the grade (Decision 4: the darkening comes before the
/// grade, so the rig lights the clouds like everything else and lightning's flash lifts them).
///
/// - [layers]: clouds cut as fixed figures (their sprites, placed by the view): moved by the
///   wind along the picture and re-entering at its other edge ([wrappedCentre]), darkened
///   toward [cloudShade] with a colour filter of its own (`ColorFilter.mode` with `srcATop`:
///   the paint's blend stays source-over, so Impeller's colour-matrix fast path never meets a
///   blend mode);
/// - [plates]: clouds painted on the plate (their boxes): a soft dark ellipse over each,
///   multiplied, which doesn't move.
///
/// It stands at the picture's rectangle [picture] (in the view's units) and clips what it
/// draws to it. Fair weather leaves everything as drawn; the darkening eases over
/// [easeSeconds] and the drift's speed over [driftEaseSeconds] (at once under reduced motion).
class DrawnClouds extends PositionComponent {
  DrawnClouds({
    required ui.Rect picture,
    required List<PositionComponent> layers,
    List<ui.Rect> plates = const [],
    required this.weather,
    super.priority,
  })  : _plates = [
          for (final p in plates) p.shift(-picture.topLeft),
        ],
        super(
          position: Vector2(picture.left, picture.top),
          size: Vector2(picture.width, picture.height),
        ) {
    for (final layer in layers) {
      layer.position.sub(position);
      _layers.add(layer);
      _starts.add(layer.position.x);
      add(layer);
    }
  }

  /// What the weather does to the clouds now.
  final CloudWeather Function() weather;

  /// Seconds the darkening takes to reach the weather's.
  static const easeSeconds = 1.5;

  /// Seconds the drift's speed takes to reach the weather's.
  static const driftEaseSeconds = 1.0;

  /// Below this darkening the clouds draw as drawn.
  static const _visible = 0.003;

  final List<PositionComponent> _layers = [];
  final List<double> _starts = [];
  final List<ui.Rect> _plates;
  final List<double> _moved = [];
  double _dark = 0;
  double _velocity = 0;
  double _shown = -1;
  double _maxDark = 0;

  /// Whether the next update is the first: a view built while the weather already holds (a
  /// pan or travel in a storm) starts where the weather stands, without easing in again.
  bool _first = true;
  final ui.Paint _platePaint = ui.Paint()..blendMode = ui.BlendMode.multiply;

  /// How far the clouds are darkened now (0..1, toward [cloudShade]).
  double get dark => _dark;

  /// The darkest the clouds have been in this view (latched for the probe: a slow frame never
  /// misses it).
  double get maxDark => _maxDark;

  /// The clouds now, in stage units (absolute): where each comes from (`layer`: a cut-out cloud
  /// that moves; `plate`: one painted on the plate), its box, how far it is darkened and how far
  /// it has moved since the view began (a plate cloud: 0).
  List<({String origin, ui.Rect box, double dark, double moved})> get clouds {
    final at = absolutePosition;
    return [
      for (final p in _plates)
        (
          origin: 'plate',
          box: p.shift(ui.Offset(at.x, at.y)),
          dark: _dark,
          moved: 0
        ),
      for (final (i, l) in _layers.indexed)
        (
          origin: 'layer',
          box: l.toAbsoluteRect(),
          dark: _dark,
          moved: i < _moved.length ? _moved[i] : 0,
        ),
    ];
  }

  @override
  void update(double dt) {
    super.update(dt);
    final now = weather();
    if (now.instant || _first) {
      _first = false;
      _dark = now.dark;
      _velocity = now.velocity;
    } else {
      _dark = _toward(_dark, now.dark, dt / easeSeconds);
      _velocity = _toward(
          _velocity,
          now.velocity,
          dt /
              driftEaseSeconds *
              math.max(1, math.max(now.drift, _velocity.abs())));
    }
    _maxDark = math.max(_maxDark, _dark);
    while (_moved.length < _layers.length) {
      _moved.add(0);
    }
    if (_velocity.abs() > 1e-6) {
      final dx = _velocity * dt;
      for (final (i, l) in _layers.indexed) {
        final half = l.size.x.abs() / 2;
        // The item's centre (an item stands on its bottom centre or its centre).
        final centre = l.position.x;
        l.position.x = wrappedCentre(centre + dx, half, size.x);
        _moved[i] += dx.abs();
      }
    }
    if ((_dark - _shown).abs() > 0.002 ||
        (_dark < _visible) != (_shown < _visible)) {
      _shown = _dark;
      _shade();
    }
  }

  /// Moves [value] toward [target] by at most [step].
  static double _toward(double value, double target, double step) {
    final delta = target - value;
    return delta.abs() <= step ? target : value + delta.sign * step;
  }

  void _shade() {
    final filter = _dark < _visible
        ? null
        : ui.ColorFilter.mode(
            ui.Color(cloudShade).withValues(alpha: _dark.clamp(0.0, 1.0)),
            ui.BlendMode.srcATop);
    for (final l in _layers) {
      if (l is SpriteComponent) l.paint.colorFilter = filter;
    }
    // A plate cloud's ellipse: a circle scaled to its box, darkest in its middle, soft to its
    // edge (a little beyond the box).
    final shade = ui.Color(cloudShade);
    _platePaint.shader = filter == null
        ? null
        : ui.Gradient.radial(
            ui.Offset.zero,
            1,
            [
              shade.withValues(alpha: _dark),
              shade.withValues(alpha: _dark),
              shade.withValues(alpha: 0),
            ],
            const [0, 0.55, 1],
          );
  }

  @override
  void render(ui.Canvas canvas) {
    if (_platePaint.shader == null) return;
    for (final p in _plates) {
      final rx = p.width * 0.62, ry = p.height * 0.62;
      if (rx <= 0 || ry <= 0) continue;
      canvas
        ..save()
        ..translate(p.center.dx, p.center.dy)
        ..scale(rx, ry)
        ..drawCircle(ui.Offset.zero, 1, _platePaint)
        ..restore();
    }
  }

  @override
  void renderTree(ui.Canvas canvas) {
    // Clipped to the picture (in the parent's units, before this component's own offset).
    canvas
      ..save()
      ..clipRect(ui.Rect.fromLTWH(position.x, position.y, size.x, size.y));
    super.renderTree(canvas);
    canvas.restore();
  }
}
