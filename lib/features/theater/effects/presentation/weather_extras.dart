// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../domain/bolt.dart';
import '../domain/stage_detail.dart';

import '../domain/effect_look.dart';
import '../domain/effect_variants.dart';
import '../domain/light_rules.dart';
import 'stage_geometry.dart';
import 'stage_light.dart' show Fading;

/// A lightning (plan weather-renderers, T4; Decisions 3 to 5): a forked bolt of light, its
/// strokes and the stage's flash. The bolt ([buildBolt]) is built and baked once per flash into
/// two half-size images (the channel; the forks), each a glow, a body and a core (at the
/// minimal level the core only); it is drawn added (plus) at the brightness of the stroke lit
/// then: the return stroke with its forks, then up to two dimmer re-strikes of the channel
/// alone ([strokesOf]). The flash over the stage is the rig's lightning light: [onFlash] gets its
/// brightness every frame (0 at the end) and the host adds it to the grade; no overlay of its
/// own. The stage shakes sideways through [onShake] (stage units; 0 at the end).
///
/// The variant's bolt shape: `none` is sheet lightning (only the flash), `zigzag` the lame
/// lightning (a short, weak bolt), `diagonal` a long bolt slanting by its angle without forks,
/// `forked` the same with up to six, four or two forks by [detail]. Under [reduceMotion] one
/// soft, slow flash without forks and no shake. The rumble comes later with sounds.
class ThunderFlash extends PositionComponent {
  ThunderFlash({
    this.lightning = const LightningLook(shape: BoltShape.diagonal),
    this.strength = LightStrength.normal,
    this.picture =
        const ui.Rect.fromLTWH(0, 0, StageGeometry.width, StageGeometry.height),
    this.detail = DetailBudget.full,
    this.reduceMotion = false,
    this.onShake,
    this.onFlash,
    int seed = 0,
    super.priority,
  })  : _seed = seed,
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  final LightningLook lightning;
  final LightStrength strength;

  /// The picture the bolt stays in (stage units).
  final ui.Rect picture;
  final DetailBudget detail;
  final bool reduceMotion;
  final void Function(double dx)? onShake;
  final void Function(double flash)? onFlash;
  final int _seed;

  double _t = 0;
  late final List<BoltStroke> strokes;

  /// The bolt (null for sheet lightning).
  Bolt? bolt;
  ({ui.Image image, ui.Rect at})? _channel, _forks;

  /// The most forks at each level.
  static int forksAt(StageDetail level) => switch (level) {
        StageDetail.full => 6,
        StageDetail.lean => 4,
        StageDetail.minimal => 2,
      };

  /// The flash's peak brightness on the stage (0..0.95).
  double get peak =>
      (lightning.flash * (0.6 + 0.65 * strength.value)).clamp(0.0, 0.95) *
      (lightning.shape == BoltShape.zigzag ? 0.6 : 1);

  /// The stage's flash now (0..1).
  double get flash =>
      boltFlashAt(strokes, _t, reduceMotion: reduceMotion) * peak;

  /// The brightest flash it has given the stage so far: each stroke's own peak once its time
  /// has come, whether or not a frame fell on that moment (a flash fades in a tenth of a second,
  /// which a slow frame steps over).
  double get struck => _struck;
  double _struck = 0;
  late final List<bool> _struckAt = List.filled(strokes.length, false);

  /// How bright the bolt's channel is now and whether its forks show.
  ({double channel, bool forks}) get shown =>
      bolt == null ? (channel: 0, forks: false) : boltAt(strokes, _t);

  /// Seconds until it removes itself.
  double get seconds => math.max(reduceMotion ? 1.6 : ThunderRules.shakeSeconds,
      (strokes.isEmpty ? 0 : strokes.last.at) + 0.7);

  @override
  Future<void> onLoad() async {
    final random = math.Random(_seed);
    final l = lightning.clamped();
    strokes = strokesOf(strength,
        flashes: l.flashes,
        extra: random.nextDouble(),
        reduceMotion: reduceMotion);
    if (l.shape == BoltShape.none) return;
    final p = picture;
    final x0 = p.left + p.width * (0.25 + 0.55 * random.nextDouble());
    final lame = l.shape == BoltShape.zigzag;
    final depth = lame ? l.length : 0.62 + 0.18 * random.nextDouble();
    final dy = p.height * depth;
    final slant = math.tan(l.angleDeg * math.pi / 180) * dy;
    final x1 = (x0 + slant + (random.nextDouble() - 0.5) * 0.2 * p.width)
        .clamp(p.left + 40, p.right - 40)
        .toDouble();
    final made = buildBolt(
      _seed,
      (x: x0, y: p.top - 10),
      (x: x1, y: p.top + dy),
      picture: (left: p.left, top: p.top, width: p.width, height: p.height),
      forks: l.shape == BoltShape.forked && !reduceMotion
          ? forksAt(detail.level)
          : 0,
    );
    bolt = made;
    _channel = _bake([made.channel], 1);
    if (made.forks.isNotEmpty) _forks = _bake(made.forks, 0.5);
  }

  /// The [lines] baked at half size: a glow, a body and a core ([width] a factor on their
  /// widths; at the minimal level the core only).
  ({ui.Image image, ui.Rect at}) _bake(
      List<List<BoltPoint>> lines, double width) {
    var left = double.infinity, top = double.infinity;
    var right = -double.infinity, bottom = -double.infinity;
    for (final line in lines) {
      for (final q in line) {
        left = math.min(left, q.x);
        top = math.min(top, q.y);
        right = math.max(right, q.x);
        bottom = math.max(bottom, q.y);
      }
    }
    const margin = 14.0;
    final at = ui.Rect.fromLTRB(
        left - margin, top - margin, right + margin, bottom + margin);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)
      ..scale(0.5)
      ..translate(-at.left, -at.top);
    final passes = detail.blurredGlow
        ? const [
            (22.0, 0xFF7896FF, 0.16),
            (8.0, 0xFFB4C8FF, 0.4),
            (2.6, 0xFFFAFCFF, 1.0),
          ]
        : const [(3.0, 0xFFF0F4FF, 1.0)];
    for (final (w, colour, alpha) in passes) {
      final paint = ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = w * width
        ..strokeJoin = ui.StrokeJoin.round
        ..strokeCap = ui.StrokeCap.round
        ..color = ui.Color(colour).withValues(alpha: alpha);
      for (final line in lines) {
        final path = ui.Path()..moveTo(line.first.x, line.first.y);
        for (final q in line.skip(1)) {
          path.lineTo(q.x, q.y);
        }
        canvas.drawPath(path, paint);
      }
    }
    final picture = recorder.endRecording();
    try {
      return (
        image: picture.toImageSync(math.max(1, (at.width / 2).ceil()),
            math.max(1, (at.height / 2).ceil())),
        at: at,
      );
    } finally {
      picture.dispose();
    }
  }

  @override
  void update(double dt) {
    _t += dt;
    for (var i = 0; i < strokes.length; i++) {
      // A stroke's peak: its start, or the end of its rise under reduced motion.
      final at = strokes[i].at + (reduceMotion ? 0.25 : 0);
      if (_struckAt[i] || at > _t) continue;
      _struckAt[i] = true;
      _struck = math.max(
          _struck, boltFlashAt(strokes, at, reduceMotion: reduceMotion) * peak);
    }
    _struck = math.max(_struck, flash);
    onFlash?.call(flash);
    if (!reduceMotion) {
      onShake?.call(
          ThunderRules.shakeAt(_t, strength) * lightning.clamped().shake);
    }
    if (_t > seconds) removeFromParent();
  }

  @override
  void onRemove() {
    onFlash?.call(0);
    onShake?.call(0);
    _channel?.image.dispose();
    _forks?.image.dispose();
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    final now = shown;
    if (now.channel <= 0) return;
    void draw(({ui.Image image, ui.Rect at}) baked, double alpha) {
      canvas.drawImageRect(
          baked.image,
          ui.Rect.fromLTWH(0, 0, baked.image.width.toDouble(),
              baked.image.height.toDouble()),
          baked.at,
          ui.Paint()
            ..color = ui.Color.from(
                alpha: alpha.clamp(0.0, 1.0), red: 0, green: 0, blue: 0)
            ..blendMode = ui.BlendMode.plus
            ..filterQuality = ui.FilterQuality.low);
    }

    final lame = lightning.shape == BoltShape.zigzag ? 0.6 : 1.0;
    if (_channel case final c?) draw(c, now.channel * lame);
    if (now.forks) {
      if (_forks case final f?) draw(f, now.channel * 0.6 * lame);
    }
  }
}

/// The golden shimmer of a sunny day (plan lighting-spike, revision 3: "sunny add light,
/// brightness, golden shimmer"; a prototype): a few warm motes drifting slowly up through the
/// light and twinkling, added (plus) over the stage. Paper: small soft dots with a four-point
/// glint now and then; crayon: tiny crayon crosses. [amount] 0..1 ([AirLook.shimmer]); under
/// [reduceMotion] they stand still and don't twinkle.
class GoldenShimmer extends PositionComponent with Fading {
  GoldenShimmer({
    this.amount = 1,
    this.colour = 0xFFFFD36B,
    this.style = EffectStyle.paper,
    this.reduceMotion = false,
    this.fadeSeconds = 2.0,
    int seed = 0,
    super.priority,
  })  : _random = math.Random(seed),
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  final double amount;
  final int colour;
  final EffectStyle style;
  final bool reduceMotion;
  @override
  final double fadeSeconds;
  final math.Random _random;

  static const int motes = 36;
  final List<double> _x = [], _y = [], _phase = [], _speed = [], _size = [];
  double _clock = 0, _shown = 0;

  @override
  Future<void> onLoad() async {
    for (var i = 0; i < motes; i++) {
      _x.add(_random.nextDouble() * StageGeometry.width);
      _y.add(_random.nextDouble() * StageGeometry.height);
      _phase.add(_random.nextDouble() * math.pi * 2);
      _speed.add(10 + _random.nextDouble() * 18);
      _size.add(8 + _random.nextDouble() * 9);
    }
  }

  @override
  void update(double dt) {
    if (!fade(dt)) return;
    _clock += dt;
    if (reduceMotion) return;
    for (var i = 0; i < _x.length; i++) {
      _y[i] -= _speed[i] * dt;
      _x[i] += math.sin(_clock * 0.4 + _phase[i]) * 6 * dt;
      if (_y[i] < -20) {
        _y[i] = StageGeometry.height + 20;
        _x[i] = _random.nextDouble() * StageGeometry.width;
      }
    }
    if (style == EffectStyle.crayon || _clock - _shown >= 1 / 12) {
      _shown = _clock;
    }
  }

  @override
  void render(ui.Canvas canvas) {
    final a = level * amount.clamp(0.0, 1.0);
    if (a <= 0.005) return;
    final c = ui.Color(colour);
    final t = _shown;
    for (var i = 0; i < _x.length; i++) {
      final twinkle = reduceMotion
          ? 0.7
          : 0.4 + 0.6 * (0.5 + 0.5 * math.sin(t * 1.6 + _phase[i]));
      final at = ui.Offset(_x[i], _y[i]);
      final r = _size[i];
      if (style == EffectStyle.paper) {
        canvas.drawCircle(
            at,
            r * 2.2,
            ui.Paint()
              ..shader = ui.Gradient.radial(at, r * 2.2, [
                c.withValues(alpha: 0.75 * a * twinkle),
                c.withValues(alpha: 0),
              ])
              ..blendMode = ui.BlendMode.plus);
        if (twinkle > 0.85) {
          final glint = ui.Paint()
            ..color = const ui.Color(0xFFFFF6D8)
                .withValues(alpha: a * (twinkle - 0.85) * 5)
            ..strokeWidth = 1.6
            ..blendMode = ui.BlendMode.plus;
          canvas
            ..drawLine(
                at - ui.Offset(r * 2, 0), at + ui.Offset(r * 2, 0), glint)
            ..drawLine(
                at - ui.Offset(0, r * 2), at + ui.Offset(0, r * 2), glint);
        }
      } else {
        final p = ui.Paint()
          ..color = c.withValues(alpha: 0.8 * a * twinkle)
          ..strokeWidth = 2.6
          ..strokeCap = ui.StrokeCap.round;
        canvas
          ..drawLine(at - ui.Offset(r, r), at + ui.Offset(r, r), p)
          ..drawLine(at - ui.Offset(r, -r), at + ui.Offset(r, -r), p);
      }
    }
  }
}
