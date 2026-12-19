// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/core/crayon.dart';

import '../domain/effect_look.dart';
import '../domain/light_rules.dart';
import 'paper_shapes.dart';
import 'stage_geometry.dart';
import 'stage_light.dart' show Fading;

/// Thunder (plan lighting-spike, item 5; a prototype, not mounted by the stage): at most two
/// soft white flashes over the stage ([ThunderRules]; no strobe) and a short sideways shake that
/// the host applies to the stage through [onShake] (stage units; 0 at the end). A paper zigzag
/// bolt shows in the sky during the first flash ([bolt]: its top, stage units). Under
/// [reduceMotion] one weak flash and no shake. The rumble comes later with sounds.
class ThunderFlash extends PositionComponent {
  ThunderFlash({
    this.strength = LightStrength.normal,
    this.onShake,
    this.bolt,
    this.style = EffectStyle.paper,
    this.reduceMotion = false,
    int seed = 0,
    super.priority,
  })  : _seed = seed,
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  final LightStrength strength;
  final void Function(double dx)? onShake;
  final ui.Offset? bolt;
  final EffectStyle style;
  final bool reduceMotion;
  final int _seed;

  double _t = 0;
  ui.Picture? _bolt;

  /// Seconds until it removes itself.
  static double get seconds => math.max(
      ThunderRules.shakeSeconds,
      ThunderRules.flashes *
          (ThunderRules.flashSeconds + ThunderRules.flashGapSeconds));

  /// The flash's brightness now.
  double get flash => reduceMotion
      ? ThunderRules.flashAt(_t, strength) *
          (_t < ThunderRules.flashSeconds ? 0.5 : 0)
      : ThunderRules.flashAt(_t, strength);

  @override
  Future<void> onLoad() async {
    final top = bolt;
    if (top == null) return;
    final recorder = ui.PictureRecorder();
    final crayon = Crayon(ui.Canvas(recorder), seed: _seed);
    final random = math.Random(_seed);
    final points = <ui.Offset>[top];
    var p = top;
    for (var i = 0; i < 5; i++) {
      p += ui.Offset((i.isEven ? 1 : -1) * (24 + random.nextDouble() * 20),
          40 + random.nextDouble() * 20);
      points.add(p);
    }
    final path = ui.Path()
      ..addPolygon([
        ...points,
        for (final q in points.reversed) q + const ui.Offset(16, -4),
      ], true);
    if (style == EffectStyle.paper) {
      crayon.shape(path, const ui.Color(0xFFFFE45C), const ui.Color(0xFFE0A21A),
          outlineWidth: 2.5);
    } else {
      crayon.line(points, const ui.Color(0xFFFFD23F), width: 7);
    }
    _bolt = recorder.endRecording();
  }

  @override
  void update(double dt) {
    _t += dt;
    if (!reduceMotion) onShake?.call(ThunderRules.shakeAt(_t, strength));
    if (_t > seconds) {
      onShake?.call(0);
      removeFromParent();
    }
  }

  @override
  void onRemove() {
    _bolt?.dispose();
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    final f = flash;
    if (_bolt case final bolt? when _t < ThunderRules.flashSeconds * 2.5) {
      canvas.drawPicture(bolt);
    }
    if (f <= 0) return;
    canvas.drawRect(
        ui.Offset.zero & size.toSize(),
        ui.Paint()
          ..color = ui.Color.fromRGBO(255, 253, 240, f)
          ..blendMode = ui.BlendMode.screen);
  }
}

/// A rainbow (plan lighting-spike, item 5; a prototype, not mounted by the stage): an arc of
/// seven bands over the stage behind the figures, fading in; [EffectStyle.paper]: bands of paper
/// cut-outs with a crayon edge and a soft shadow; [EffectStyle.crayon]: crayon strokes along
/// each band. [arc] is the outer circle's bounds (stage units; default a wide arc from the
/// left third to the right third, its foot on the stage's lower third).
class PaperRainbow extends PositionComponent with Fading {
  PaperRainbow({
    this.arc,
    this.style = EffectStyle.paper,
    this.strength = LightStrength.normal,
    this.fadeSeconds = 2.0,
    int seed = 0,
    super.priority,
  })  : _seed = seed,
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  final ui.Rect? arc;
  final EffectStyle style;
  final LightStrength strength;
  @override
  final double fadeSeconds;
  final int _seed;

  ui.Image? _image;

  static const List<int> colours = [
    0xFFE85D5D,
    0xFFF29D3A,
    0xFFF6D55C,
    0xFF7CC36B,
    0xFF5DA9DD,
    0xFF6C6FD1,
    0xFFA66CC9,
  ];

  ui.Rect get _arc =>
      arc ??
      ui.Rect.fromCenter(
          center: const ui.Offset(
              StageGeometry.width / 2, StageGeometry.height * 0.72),
          width: StageGeometry.width * 0.8,
          height: StageGeometry.height * 1.1);

  @override
  Future<void> onLoad() async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final crayon = Crayon(canvas, seed: _seed);
    final outer = _arc;
    final band = outer.width * 0.022;
    for (final (i, c) in colours.indexed) {
      final r = outer.deflate(band * i);
      final inner = r.deflate(band);
      final path = ui.Path()
        ..addArc(r, math.pi, math.pi)
        ..arcTo(inner, 0, -math.pi, false)
        ..close();
      final colour = ui.Color(c);
      if (style == EffectStyle.paper) {
        canvas.drawPath(
            path.shift(const ui.Offset(3, 5)),
            ui.Paint()
              ..color = const ui.Color(0x22000000)
              ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 3));
        crayon.shape(path, colour, darker(colour, 0.3), outlineWidth: 1.6);
      } else {
        final mid = r.deflate(band / 2);
        for (var k = 0; k < 3; k++) {
          final wobble = mid.inflate((k - 1) * band * 0.25);
          final points = [
            for (var a = math.pi; a <= 2 * math.pi + 0.001; a += math.pi / 40)
              wobble.center +
                  ui.Offset(math.cos(a) * wobble.width / 2,
                      math.sin(a) * wobble.height / 2),
          ];
          crayon.line(points, colour.withValues(alpha: 0.85),
              width: band * 0.45);
        }
      }
    }
    // Drawn once into an image: replaying the crayon strokes and the shadows' blur every frame
    // cost ~90 ms of raster on the iPhone simulator (the lab's bench).
    final picture = recorder.endRecording();
    try {
      _image = picture.toImageSync(
          StageGeometry.width.toInt(), StageGeometry.height.toInt());
    } finally {
      picture.dispose();
    }
  }

  @override
  void update(double dt) => fade(dt);

  @override
  void onRemove() {
    _image?.dispose();
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    final image = _image;
    if (image == null || level <= 0) return;
    final alpha = level * (0.55 + 0.45 * strength.value);
    canvas.drawImage(
        image,
        ui.Offset.zero,
        ui.Paint()
          ..color = ui.Color.fromRGBO(0, 0, 0, alpha)
          ..filterQuality = ui.FilterQuality.low);
  }
}

/// A soft grey fog drifting over the stage (plan lighting-spike, revision 3: "foggy create some
/// gray fog effect"; a prototype, not mounted by the stage). Three wide bands, each a picture
/// drawn once (paper: torn pale paper strips with a soft edge; crayon: long wavy grey strokes),
/// slide slowly sideways and wrap around; the lowest band is the densest. [amount] 0..1 is the
/// fog's thickness ([AirLook.fog]); [front] draws a thinner veil meant for the layer above the
/// figures. Under [reduceMotion] the bands stand still.
class PaperFog extends PositionComponent with Fading {
  PaperFog({
    required this.amount,
    this.colour = 0xFFE4E7EB,
    this.style = EffectStyle.paper,
    this.front = false,
    this.reduceMotion = false,
    this.fadeSeconds = 2.0,
    int seed = 0,
    super.priority,
  })  : _seed = seed,
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  final double amount;
  final int colour;
  final EffectStyle style;
  final bool front;
  final bool reduceMotion;
  @override
  final double fadeSeconds;
  final int _seed;

  final List<ui.Image> _bands = [];
  double _clock = 0, _shown = 0;

  /// Each band: its middle (share of the height), its height (share), its speed (stage units a
  /// second) and its opacity.
  List<(double, double, double, double)> get _layout => front
      ? const [(0.84, 0.32, 14, 0.45)]
      : const [
          (0.38, 0.34, 9, 0.45),
          (0.62, 0.4, -12, 0.6),
          (0.86, 0.4, 16, 0.8)
        ];

  @override
  Future<void> onLoad() async {
    for (final (i, (_, h, _, _)) in _layout.indexed) {
      _bands.add(_paintBand(StageGeometry.height * h, _seed * 7 + i));
    }
  }

  ui.Image _paintBand(double height, int seed) {
    const width = StageGeometry.width;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final random = math.Random(seed);
    final c = ui.Color(colour);
    if (style == EffectStyle.paper) {
      // Overlapping soft blobs along the band, like torn strips of tissue paper.
      for (var i = 0; i < 26; i++) {
        final x = random.nextDouble() * width;
        final y = height * (0.35 + random.nextDouble() * 0.3);
        final w = 260 + random.nextDouble() * 360;
        final h = height * (0.35 + random.nextDouble() * 0.3);
        for (final dx in const [-width, 0.0, width]) {
          canvas.drawOval(
              ui.Rect.fromCenter(
                  center: ui.Offset(x + dx, y), width: w, height: h),
              ui.Paint()
                ..color = c.withValues(alpha: 0.32)
                ..maskFilter =
                    ui.MaskFilter.blur(ui.BlurStyle.normal, h * 0.18));
        }
      }
    } else {
      final crayon = Crayon(canvas, seed: seed);
      for (var i = 0; i < 70; i++) {
        final x = random.nextDouble() * width;
        final y = height * (0.2 + random.nextDouble() * 0.6);
        final len = 180 + random.nextDouble() * 320;
        for (final dx in const [-width, 0.0, width]) {
          crayon.line([
            for (var k = 0; k <= 6; k++)
              ui.Offset(x + dx + len * k / 6, y + math.sin(k * 1.1 + i) * 6),
          ], c.withValues(alpha: 0.35), width: 9);
        }
      }
    }
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(width.toInt(), height.ceil());
    } finally {
      picture.dispose();
    }
  }

  @override
  void update(double dt) {
    if (!fade(dt)) return;
    _clock += dt;
    if (style == EffectStyle.crayon || _clock - _shown >= 1 / 12) {
      _shown = _clock;
    }
  }

  @override
  void onRemove() {
    for (final b in _bands) {
      b.dispose();
    }
    _bands.clear();
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    final a = level * amount.clamp(0.0, 1.0);
    if (a <= 0.005 || _bands.isEmpty) return;
    const width = StageGeometry.width;
    final t = reduceMotion ? 0.0 : _shown;
    for (final (i, (mid, _, speed, opacity)) in _layout.indexed) {
      if (i >= _bands.length) break;
      final image = _bands[i];
      final top = StageGeometry.height * mid - image.height / 2;
      final shift = (t * speed) % width;
      final paint = ui.Paint()
        ..color = ui.Color.fromRGBO(0, 0, 0, (a * opacity).clamp(0.0, 1.0))
        ..filterQuality = ui.FilterQuality.low;
      for (final x in [shift - width, shift]) {
        canvas.drawImage(image, ui.Offset(x, top), paint);
      }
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
