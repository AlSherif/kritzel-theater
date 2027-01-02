// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../domain/light_rules.dart';
import 'stage_geometry.dart';
import 'stage_light.dart' show Fading;

/// The glow of one light source (plan lighting-spike, item 1, Decision 3; mounted by the stage's
/// light layer since plan lights-and-toolkit), drawn over the graded stage, undimmed by the
/// night.
///
/// Two shapes are tried:
/// - around the source's [box] (stage units; a light source painted on the plate, or any
///   figure): a soft disc reaching [GlowLook.reach] times the box's half size beyond it;
/// - from a [mask] (the cut-out's art, or the plate cut at the box with its ink kept): the
///   silhouette widened, tinted and blurred, so the glow follows the drawn shape (drawn
///   [mirrored] for a figure looking left). The glow owns the [mask] and disposes it when
///   removed, unless [ownsMask] is false (a sprite the stage holds).
///
/// A lamp's, a window's or a moon's middle is never burnt out to white (ADR-0036 "Amendment: a
/// light takes its share"): its core is screened over the drawing in a deeper tone, near white
/// only in its very middle, and a cut-out's halo leaves its shape out, so its strokes stay
/// seen. The sun and the stars keep the light added.
///
/// A smooth glow: no crayon strokes since plan lights-quick-wins, and
/// no rays around a sun (owner, 2026-12-30: its glow alone). Stars twinkle slowly (0.3 Hz),
/// flames breathe (0.8 Hz, never a flicker), in steps of 1/12 s; nothing moves under
/// [reduceMotion].
class LightGlow extends PositionComponent with Fading {
  LightGlow({
    required this.look,
    required this.box,
    this.mask,
    this.ownsMask = true,
    this.mirrored = false,
    this.reduceMotion = false,
    this.fadeSeconds = 1.2,
    int seed = 0,
    super.priority,
  })  : _seed = seed,
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  /// The look (day and night, weather, strength); the host may change it, the strength eases
  /// over 0.8 s.
  GlowLook look;

  /// The source's box (stage units); the host may move it.
  ui.Rect box;
  final ui.Image? mask;
  final bool ownsMask;
  final bool mirrored;
  final bool reduceMotion;
  @override
  final double fadeSeconds;
  final int _seed;

  /// The soft glow's halo and core, drawn once per colour and shape (at full strength) and
  /// then only scaled and faded: a gradient drawn anew each frame costs too much on a slow
  /// GPU (the emulators' software rendering, plan lights-and-toolkit).
  ({String key, ui.Image halo, ui.Image core})? _soft;
  double _clock = 0;
  double _shownClock = 0;
  double _strength = -1;

  /// The radius of the source (stage units): half its box's longer side.
  double get sourceRadius => math.max(box.width, box.height) / 2;

  /// The glow's outer radius (stage units).
  double get outerRadius => sourceRadius * (1 + look.reach);

  /// The strength drawn now (eased, with the twinkle or the breathing).
  double get shownStrength {
    var s = math.max(0.0, _strength) * level;
    if (reduceMotion) return s;
    final t = _shownClock;
    if (look.twinkleHz > 0) {
      s *= 0.72 + 0.28 * math.sin(t * 2 * math.pi * look.twinkleHz + _seed);
    }
    if (look.flickerHz > 0) {
      s *= 0.88 +
          0.08 * math.sin(t * 2 * math.pi * look.flickerHz) +
          0.04 * math.sin(t * 2 * math.pi * look.flickerHz * 2.3 + 1);
    }
    return s;
  }

  @override
  void update(double dt) {
    if (!fade(dt)) return;
    _clock += dt;
    _strength = _strength < 0
        ? look.strength
        : _strength + (look.strength - _strength) * math.min(1, dt / 0.8);
    // It moves in steps of 1/12 s.
    if (_clock - _shownClock >= 1 / 12) {
      _shownClock = _clock;
    }
  }

  bool _maskReleased = false;

  @override
  void onRemove() {
    // Safe to run twice: Flame may remove a glow that is fading out itself and, in the same
    // frame, with its parent (seen on a slow emulator at a scene change).
    _disposeSoft();
    _disposeBaked();
    _left?.image.dispose();
    _left = null;
    if (ownsMask && !_maskReleased) {
      _maskReleased = true;
      mask?.dispose();
    }
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    final s = shownStrength;
    if (s <= 0.005) return;
    final colour = ui.Color(look.colour);
    if (mask != null) {
      _maskGlow(canvas, colour, s);
    } else {
      _softGlow(canvas, colour, s);
    }
    if (look.kind == LightSourceKind.star) _sparkle(canvas, colour, s);
  }

  void _softGlow(ui.Canvas canvas, ui.Color colour, double s) {
    final c = box.center;
    final r0 = sourceRadius, r = outerRadius;
    if (r <= 0) return;
    final inner = (r0 * look.core / r).clamp(0.0, 0.9);
    final ring = math.max(inner, r0 / r);
    final key =
        '${look.kind.name}/${colour.toARGB32()}/${ring.toStringAsFixed(3)}';
    final soft = _soft?.key == key ? _soft! : _paintSoft(key, colour, ring);
    // A coloured halo over the paper (shows by day), then light added in its middle (shows at
    // night); both at full strength in their images, faded to [s] here (a lamp's halo less, so a
    // lamp by day still glows faintly).
    ui.Paint at(double alpha) => ui.Paint()
      ..color = ui.Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0))
      ..filterQuality = ui.FilterQuality.low;
    canvas.drawImageRect(soft.halo, _softSource,
        ui.Rect.fromCircle(center: c, radius: r), at(_adds ? s : 1.8 * s));
    final core = ui.Rect.fromCircle(center: c, radius: r * 0.6);
    if (_adds) {
      canvas.drawImageRect(
          soft.core, _softSource, core, at(s)..blendMode = ui.BlendMode.plus);
    } else {
      _screen(canvas, soft.core, core, s);
    }
  }

  /// Screens [light] at [strength] over [at]: `picture × (1 − light) + light`, in two
  /// draws. [ui.BlendMode.screen] does it in one, but Impeller copies the whole picture for it
  /// where the GPU can't read it back, for every glow: the heaviest night scene lost a third of
  /// its frames where the GPU is the limit (the tablet emulator, 2027-01-02).
  void _screen(ui.Canvas canvas, ui.Image light, ui.Rect at, double strength) {
    final step = (strength.clamp(0.0, 1.0) * _steps).round();
    final source = ui.Offset.zero &
        ui.Size(light.width.toDouble(), light.height.toDouble());
    canvas
      ..drawImageRect(
          _rest(light, step),
          source,
          at,
          ui.Paint()
            ..filterQuality = ui.FilterQuality.low
            ..blendMode = ui.BlendMode.modulate)
      ..drawImageRect(
          light,
          source,
          at,
          ui.Paint()
            ..color = ui.Color.fromRGBO(0, 0, 0, step / _steps)
            ..filterQuality = ui.FilterQuality.low
            ..blendMode = ui.BlendMode.plus);
  }

  /// The steps a screened light fades in; what it leaves of the picture is a picture of its own
  /// per step, drawn when the step changes.
  static const int _steps = 64;
  ({ui.Image light, int step, ui.Image image})? _left;

  /// What [light] leaves of the picture under it at [step]: `1 − light × step / _steps`. Drawn
  /// ahead, since Impeller forgets the blend mode of an image with a colour filter.
  ui.Image _rest(ui.Image light, int step) {
    if (_left case final left?
        when identical(left.light, light) && left.step == step) {
      return left.image;
    }
    _left?.image.dispose();
    final a = step / _steps;
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..saveLayer(
          null,
          ui.Paint()
            ..colorFilter = ui.ColorFilter.matrix([
              for (var row = 0; row < 3; row++) ...[
                for (var col = 0; col < 4; col++) col == row ? -a : 0,
                255,
              ],
              ...[0, 0, 0, 1, 0],
            ]))
      ..drawPaint(ui.Paint())
      ..drawImage(light, ui.Offset.zero, ui.Paint())
      ..restore();
    final picture = recorder.endRecording();
    try {
      final image = picture.toImageSync(light.width, light.height);
      _left = (light: light, step: step, image: image);
      return image;
    } finally {
      picture.dispose();
    }
  }

  /// Whether its light is added up to white (the sun's and the stars').
  bool get _adds =>
      look.kind == LightSourceKind.sun || look.kind == LightSourceKind.star;

  /// [c] with its weaker channels weaker still: screened it warms more than it whitens.
  static ui.Color _deep(ui.Color c) => ui.Color.from(
      alpha: 1, red: c.r * c.r, green: c.g * c.g, blue: c.b * c.b);

  /// The soft glow's halo image now (null before the first frame or with a mask).
  @visibleForTesting
  ui.Image? get softHalo => _soft?.halo;

  static const double _softSize = 128;
  static const ui.Rect _softSource =
      ui.Rect.fromLTWH(0, 0, _softSize, _softSize);

  ({String key, ui.Image halo, ui.Image core}) _paintSoft(
      String key, ui.Color colour, double ring) {
    _disposeSoft();
    ui.Image circle(List<ui.Color> colours, List<double>? stops) {
      const half = _softSize / 2;
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawCircle(
          const ui.Offset(half, half),
          half,
          ui.Paint()
            ..shader = ui.Gradient.radial(
                const ui.Offset(half, half), half, colours, stops));
      final picture = recorder.endRecording();
      try {
        return picture.toImageSync(_softSize.toInt(), _softSize.toInt());
      } finally {
        picture.dispose();
      }
    }

    // A window's pale yellow would turn green over the blue night: deeper still.
    final window = look.kind == LightSourceKind.window;
    final deep = window ? _deep(_deep(colour)) : _deep(colour);
    // A moon's colour is nearly white already, a window has no lamp in its middle.
    final most = look.kind == LightSourceKind.moon
        ? 0.5
        : window
            ? 0.6
            : 0.95;
    final white = window ? 0.0 : 0.45;
    final soft = _adds
        ? (
            key: key,
            halo: circle([
              colour.withValues(alpha: 0.45),
              colour.withValues(alpha: 0.22),
              colour.withValues(alpha: 0.06),
              colour.withValues(alpha: 0),
            ], [
              0,
              ring,
              0.7,
              1
            ]),
            core: circle([
              colour.withValues(alpha: 0.32),
              colour.withValues(alpha: 0),
            ], null),
          )
        : (
            key: key,
            halo: circle([
              for (final a in const [0.34, 0.32, 0.2, 0.09, 0.03, 0.0])
                (window ? _deep(colour) : colour).withValues(alpha: a),
            ], const [
              0,
              0.14,
              0.34,
              0.55,
              0.78,
              1
            ]),
            core: circle([
              ui.Color.lerp(deep, const ui.Color(0xFFFFFFFF), white)!
                  .withValues(alpha: most),
              deep.withValues(alpha: 0.95 * most),
              deep.withValues(alpha: 0.4 * most),
              deep.withValues(alpha: 0),
            ], const [
              0,
              0.3,
              0.62,
              1
            ]),
          );
    _soft = soft;
    return soft;
  }

  void _disposeSoft() {
    _soft?.halo.dispose();
    _soft?.core.dispose();
    _soft = null;
  }

  /// The silhouette widened by the reach, tinted and blurred, twice: a wide soft halo and a
  /// tight bright rim (like the stage's speaker glow).
  void _maskGlow(ui.Canvas canvas, ui.Color colour, double s) {
    if (mirrored) {
      canvas
        ..save()
        ..translate(box.center.dx, 0)
        ..scale(-1, 1)
        ..translate(-box.center.dx, 0);
    }
    if (_adds) {
      final reach = sourceRadius * look.reach;
      // Line art has little ink to grow from: the halo is drawn three times over.
      _layer(canvas, box, colour, reach, 0.9 * s, ui.BlendMode.srcOver);
      _layer(canvas, box, colour, reach * 0.6, 0.8 * s, ui.BlendMode.srcOver);
      _layer(canvas, box, colour, reach * 0.25, 0.8 * s, ui.BlendMode.plus);
    } else {
      final baked = _bakedGlow(colour);
      final halo = baked.halo.image, strength = s / baked.at;
      canvas.drawImageRect(
          halo,
          ui.Offset.zero &
              ui.Size(halo.width.toDouble(), halo.height.toDouble()),
          box.inflate(baked.halo.margin),
          ui.Paint()
            ..color = ui.Color.fromRGBO(0, 0, 0, strength.clamp(0.0, 1.0))
            ..filterQuality = ui.FilterQuality.low);
      _screen(
          canvas, baked.light.image, box.inflate(baked.light.margin), strength);
    }
    if (mirrored) canvas.restore();
  }

  /// The mask in [at] widened by [radius], tinted [colour] at [alpha] and blurred.
  void _layer(ui.Canvas canvas, ui.Rect at, ui.Color colour, double radius,
      double alpha, ui.BlendMode mode) {
    final sigma = radius * 0.5 + 0.5;
    canvas.saveLayer(
      at.inflate(radius * 3),
      ui.Paint()
        ..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
        ..colorFilter = ui.ColorFilter.mode(
            colour.withValues(alpha: alpha.clamp(0.0, 1.0)), ui.BlendMode.srcIn)
        ..blendMode = mode,
    );
    _mask(canvas, at.inflate(radius * 0.3),
        ui.Paint()..filterQuality = ui.FilterQuality.low);
    canvas.restore();
  }

  void _mask(ui.Canvas canvas, ui.Rect at, ui.Paint paint) {
    final image = mask!;
    canvas.drawImageRect(
        image,
        ui.Offset.zero &
            ui.Size(image.width.toDouble(), image.height.toDouble()),
        at,
        paint);
  }

  /// The glow of a cut-out lamp, window or moon, drawn once at its strength and then only faded
  /// and moved, instead of four or five blurred layers anew in each frame.
  _BakedGlow? _baked;

  _BakedGlow _bakedGlow(ui.Color colour) {
    // It follows the strength as it eases (a new look must not show at once), in steps, so that
    // not every frame draws it anew; the twinkle, the flicker and the fade only dim it.
    final strength = ((_strength * 20 - 0.01).ceil() / 20).clamp(0.05, 1.0);
    final key = '${look.kind.name}/${colour.toARGB32()}/$strength/'
        '${look.reach.toStringAsFixed(2)}/${box.width.round()}/${box.height.round()}';
    if (_baked case final baked? when baked.key == key) return baked;
    _disposeBaked();
    final reach = sourceRadius * look.reach;
    // The halo goes round the shape and leaves it out, so the drawing in the scenery, and a
    // figure in front of it, stay seen; the light inside is screened over them. All of it is
    // soft: the drawing's outline must not show on a figure.
    // Widened by 0.3 and blurred by 0.5 of the reach, it ends before twice the reach.
    final halo = _bake(reach * 2 + 2, 384, (canvas, at) {
      _layer(canvas, at, colour, reach, 0.95 * strength, ui.BlendMode.srcOver);
      _layer(canvas, at, colour, reach * 0.5, 0.9 * strength,
          ui.BlendMode.srcOver);
      _layer(canvas, at, colour, reach * 0.12, strength, ui.BlendMode.dstOut);
    });
    final light = _bake(reach * 0.36 + 2, 512, (canvas, at) {
      if (look.kind != LightSourceKind.moon) {
        _layer(canvas, at, colour, reach * 0.12, 0.3 * strength,
            ui.BlendMode.srcOver);
        return;
      }
      // No lamp of the stage lights the moon: its own drawing shines, a little soft.
      final sigma = reach * 0.03 + 0.3;
      _mask(
          canvas,
          at,
          ui.Paint()
            ..color = ui.Color.fromRGBO(0, 0, 0, strength)
            ..colorFilter = ui.ColorFilter.mode(colour, ui.BlendMode.modulate)
            ..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
            ..filterQuality = ui.FilterQuality.medium);
    });
    return _baked = (key: key, at: strength, halo: halo, light: light);
  }

  /// A picture of the box with [margin] around it, painted by [paint] in stage units; its longer
  /// side at most [most] pixels.
  ({ui.Image image, double margin}) _bake(double margin, int most,
      void Function(ui.Canvas canvas, ui.Rect at) paint) {
    final size = box.inflate(margin).size;
    final scale = math.min(1.5, most / math.max(1, size.longestSide));
    final width = math.max(1, (size.width * scale).ceil());
    final height = math.max(1, (size.height * scale).ceil());
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)
      ..scale(width / size.width, height / size.height);
    paint(canvas, ui.Offset(margin, margin) & box.size);
    final picture = recorder.endRecording();
    try {
      return (image: picture.toImageSync(width, height), margin: margin);
    } finally {
      picture.dispose();
    }
  }

  void _disposeBaked() {
    _baked?.halo.image.dispose();
    _baked?.light.image.dispose();
    _baked = null;
  }

  /// A star's tight four-pointed sparkle.
  void _sparkle(ui.Canvas canvas, ui.Color colour, double s) {
    final c = box.center;
    final r = outerRadius * 0.9;
    final paint = ui.Paint()
      ..color = const ui.Color(0xFFFFFFFF).withValues(alpha: 0.8 * s)
      ..blendMode = ui.BlendMode.plus;
    for (final (dx, dy) in [(1.0, 0.0), (0.0, 1.0)]) {
      final path = ui.Path()
        ..moveTo(c.dx - dx * r, c.dy - dy * r)
        ..lineTo(c.dx + dy * r * 0.08, c.dy + dx * r * 0.08)
        ..lineTo(c.dx + dx * r, c.dy + dy * r)
        ..lineTo(c.dx - dy * r * 0.08, c.dy - dx * r * 0.08)
        ..close();
      canvas.drawPath(path, paint);
    }
  }
}

/// A cut-out light's glow as pictures: the halo round its shape and the light screened over it,
/// each with its margin around the box, drawn at the strength [at].
typedef _BakedGlow = ({
  String key,
  double at,
  ({ui.Image image, double margin}) halo,
  ({ui.Image image, double margin}) light,
});
