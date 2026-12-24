// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:kritzel_theater/core/crayon.dart';

import '../domain/effect_look.dart';
import '../domain/effect_variants.dart';
import '../domain/light_rules.dart';
import '../domain/look_grade.dart';
import '../domain/look_style.dart';
import 'paper_shapes.dart';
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
/// [EffectStyle.paper]: a smooth glow (the sun with soft paper rays); [EffectStyle.crayon]: the
/// a soft glow under short diagonal crayon strokes near the source. Stars twinkle slowly (0.3 Hz), flames breathe
/// (0.8 Hz, never a flicker), the sun's rays turn slowly; nothing moves under [reduceMotion].
class LightGlow extends PositionComponent with Fading {
  LightGlow({
    required GlowLook look,
    required this.box,
    this.mask,
    this.ownsMask = true,
    this.mirrored = false,
    this.style = EffectStyle.paper,
    this.reduceMotion = false,
    this.fadeSeconds = 1.2,
    int seed = 0,
    super.priority,
  })  : _look = look,
        _seed = seed,
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  GlowLook _look;

  /// The source's box (stage units); the host may move it.
  ui.Rect box;
  final ui.Image? mask;
  final bool ownsMask;
  final bool mirrored;
  final EffectStyle style;
  final bool reduceMotion;
  @override
  final double fadeSeconds;
  final int _seed;

  ui.Image? _crayon;

  /// The soft glow's halo and core, drawn once per colour and shape (at full strength) and
  /// then only scaled and faded: a gradient drawn anew each frame costs too much on a slow
  /// GPU (the emulators' software rendering, plan lights-and-toolkit).
  ({String key, ui.Image halo, ui.Image core})? _soft;
  double _clock = 0;
  double _shownClock = 0;
  double _strength = -1;

  GlowLook get look => _look;

  /// Changes the look (day and night, weather, strength): the strength eases over 0.8 s.
  set look(GlowLook value) {
    final rebuild = value.colour != _look.colour || value.reach != _look.reach;
    _look = value;
    if (rebuild && _crayon != null) {
      _crayon!.dispose();
      _crayon = null;
    }
  }

  /// The radius of the source (stage units): half its box's longer side.
  double get sourceRadius => math.max(box.width, box.height) / 2;

  /// The glow's outer radius (stage units).
  double get outerRadius => sourceRadius * (1 + _look.reach);

  /// The strength drawn now (eased, with the twinkle or the breathing).
  double get shownStrength {
    var s = math.max(0.0, _strength) * level;
    if (reduceMotion) return s;
    final t = _shownClock;
    if (_look.twinkleHz > 0) {
      s *= 0.72 + 0.28 * math.sin(t * 2 * math.pi * _look.twinkleHz + _seed);
    }
    if (_look.flickerHz > 0) {
      s *= 0.88 +
          0.08 * math.sin(t * 2 * math.pi * _look.flickerHz) +
          0.04 * math.sin(t * 2 * math.pi * _look.flickerHz * 2.3 + 1);
    }
    return s;
  }

  @override
  void update(double dt) {
    if (!fade(dt)) return;
    _clock += dt;
    _strength = _strength < 0
        ? _look.strength
        : _strength + (_look.strength - _strength) * math.min(1, dt / 0.8);
    // The paper style moves in steps of 1/12 s, like the particles.
    if (style == EffectStyle.crayon || _clock - _shownClock >= 1 / 12) {
      _shownClock = _clock;
    }
  }

  bool _maskReleased = false;

  @override
  void onRemove() {
    // Safe to run twice: Flame may remove a glow that is fading out itself and, in the same
    // frame, with its parent (seen on a slow emulator at a scene change).
    _crayon?.dispose();
    _crayon = null;
    _disposeSoft();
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
    final colour = ui.Color(_look.colour);
    if (mask != null) {
      _maskGlow(canvas, colour, s);
    } else if (style == EffectStyle.crayon) {
      _softGlow(canvas, colour, s * 0.6);
      _crayonGlow(canvas, s);
    } else {
      _softGlow(canvas, colour, s);
    }
    if (_look.rays) _rays(canvas, colour, s);
    if (_look.kind == LightSourceKind.star) _sparkle(canvas, colour, s);
  }

  void _softGlow(ui.Canvas canvas, ui.Color colour, double s) {
    final c = box.center;
    final r0 = sourceRadius, r = outerRadius;
    if (r <= 0) return;
    final inner = (r0 * _look.core / r).clamp(0.0, 0.9);
    final ring = math.max(inner, r0 / r);
    final key = '${colour.toARGB32()}/${ring.toStringAsFixed(3)}';
    final soft = _soft?.key == key ? _soft! : _paintSoft(key, colour, ring);
    // A coloured halo over the paper (shows by day), then light added in its middle (shows at
    // night); both at full strength in their images, faded to [s] here.
    final paint = ui.Paint()
      ..color = ui.Color.fromRGBO(0, 0, 0, s.clamp(0.0, 1.0))
      ..filterQuality = ui.FilterQuality.low;
    canvas
      ..drawImageRect(soft.halo, _softSource,
          ui.Rect.fromCircle(center: c, radius: r), paint)
      ..drawImageRect(
          soft.core,
          _softSource,
          ui.Rect.fromCircle(center: c, radius: r * 0.6),
          paint..blendMode = ui.BlendMode.plus);
  }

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

    final soft = (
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
    );
    _soft = soft;
    return soft;
  }

  void _disposeSoft() {
    _soft?.halo.dispose();
    _soft?.core.dispose();
    _soft = null;
  }

  void _crayonGlow(ui.Canvas canvas, double s) {
    final image = _crayon ??= _paintCrayonGlow();
    // The strokes stay near the source; the soft glow under them carries the reach.
    final r = sourceRadius + (outerRadius - sourceRadius) * 0.55;
    canvas.drawImageRect(
        image,
        ui.Offset.zero &
            ui.Size(image.width.toDouble(), image.height.toDouble()),
        ui.Rect.fromCircle(center: box.center, radius: r),
        ui.Paint()
          ..color = ui.Color.fromRGBO(0, 0, 0, (0.8 * s).clamp(0.0, 1.0))
          ..filterQuality = ui.FilterQuality.low);
  }

  /// The glow coloured in with crayon: short diagonal strokes, dense near the source and
  /// fading outward, like a child colouring a halo.
  ui.Image _paintCrayonGlow() {
    const size = 512.0;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final crayon = Crayon(canvas, seed: _seed);
    final random = math.Random(_seed);
    const c = ui.Offset(size / 2, size / 2);
    final r0 = size / 2 / (1 + _look.reach);
    final colour = ui.Color(_look.colour);
    const dir = ui.Offset(0.8, -0.6);
    for (var i = 0; i < 180; i++) {
      final a = random.nextDouble() * 2 * math.pi;
      final t = math.sqrt(random.nextDouble());
      final r = r0 * 0.7 + t * (size / 2 - r0 * 0.7) * 0.92;
      final at = c + ui.Offset(math.cos(a), math.sin(a)) * r;
      final length = 14 + random.nextDouble() * 22;
      final fade = math.pow(1 - t, 1.4).toDouble();
      crayon.line([
        at - dir * (length / 2),
        at + dir * (length / 2)
      ], colour.withValues(alpha: 0.1 + 0.55 * fade), width: 4.5);
    }
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(size.toInt(), size.toInt());
    } finally {
      picture.dispose();
    }
  }

  /// The silhouette widened by the reach, tinted and blurred, twice: a wide soft halo and a
  /// tight bright rim (like the stage's speaker glow).
  void _maskGlow(ui.Canvas canvas, ui.Color colour, double s) {
    final image = mask!;
    final reach = sourceRadius * _look.reach;
    void layer(double radius, double alpha, ui.BlendMode mode) {
      final sigma = radius * 0.5 + 0.5;
      canvas.saveLayer(
        box.inflate(radius * 3),
        ui.Paint()
          ..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
          ..colorFilter = ui.ColorFilter.mode(
              colour.withValues(alpha: alpha.clamp(0.0, 1.0)),
              ui.BlendMode.srcIn)
          ..blendMode = mode,
      );
      final grown = box.inflate(radius * 0.3);
      canvas.drawImageRect(
          image,
          ui.Offset.zero &
              ui.Size(image.width.toDouble(), image.height.toDouble()),
          grown,
          ui.Paint()..filterQuality = ui.FilterQuality.low);
      canvas.restore();
    }

    if (mirrored) {
      canvas
        ..save()
        ..translate(box.center.dx, 0)
        ..scale(-1, 1)
        ..translate(-box.center.dx, 0);
    }
    // Line art has little ink to grow from: the halo is drawn three times over.
    layer(reach, 0.9 * s, ui.BlendMode.srcOver);
    layer(reach * 0.6, 0.8 * s, ui.BlendMode.srcOver);
    layer(reach * 0.25, 0.8 * s, ui.BlendMode.plus);
    if (mirrored) canvas.restore();
  }

  /// The sun's rays: soft wedges turning slowly (paper), or crayon strokes (crayon).
  void _rays(ui.Canvas canvas, ui.Color colour, double s) {
    final c = box.center;
    final r0 = sourceRadius * 0.9, r1 = outerRadius * 0.95;
    final turn = reduceMotion ? 0.0 : _shownClock * 0.05;
    final count = _look.rayCount;
    final droop = _look.droop.clamp(0.0, 1.0);
    for (var i = 0; i < count; i++) {
      final a = turn + i * 2 * math.pi / count;
      final long = i.isEven ? 1.0 : 0.75;
      // A drooping ray sags toward the ground (the boring sun).
      final tip = c +
          ui.Offset(math.cos(a), math.sin(a)) * (r0 + (r1 - r0) * long) +
          ui.Offset(0, (r1 - r0) * long * droop * 0.8);
      final left = c + ui.Offset(math.cos(a - 0.09), math.sin(a - 0.09)) * r0;
      final right = c + ui.Offset(math.cos(a + 0.09), math.sin(a + 0.09)) * r0;
      final path = ui.Path()
        ..moveTo(left.dx, left.dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(right.dx, right.dy)
        ..close();
      canvas.drawPath(
          path,
          ui.Paint()
            ..shader = ui.Gradient.linear(c, tip, [
              colour.withValues(alpha: 0.45 * s),
              colour.withValues(alpha: 0),
            ]));
    }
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

/// The small paper moon or sun in a top corner, with its glow, and a few small glowing stars at
/// night (plan lighting-spike, item 2; [cornerSky] decides what is added): small and out of the
/// way (the owner: "as small and out of the way as possible").
class CornerSky extends PositionComponent with Fading {
  CornerSky({
    required this.time,
    required this.sky,
    this.strength = LightStrength.normal,
    this.style = EffectStyle.paper,
    this.mood = EffectMood.cheerful,
    this.weather = StageWeather.clear,
    this.reduceMotion = false,
    this.bodies = SkyBodiesLook.plain,
    this.glowScale = GlowScale.none,
    this.glowFactor = 1,
    this.bodyPosition,
    int seed = 0,
    super.priority,
  })  : _random = math.Random(seed),
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  final SkyTime time;
  final ({bool sun, bool moon, int stars, bool right}) sky;
  final LightStrength strength;
  final EffectStyle style;
  final EffectMood mood;
  final StageWeather weather;
  final bool reduceMotion;

  /// The looks spike's sky variants (plan looks-spike, items 2, 5 and 6): the bodies' size, the
  /// sun's rays and their droop, a full moon, the stars' size and twinkle; [glowScale] the scene
  /// looks' scaling of every glow (the boring look's tiny glows); [glowFactor] the time of day's
  /// factor on the body's glow (a moonlit night's strong moon); [bodyPosition] where the body
  /// stands instead of the top corner (the low sun of a sunrise or sunset, stage units).
  final SkyBodiesLook bodies;
  final GlowScale glowScale;
  final double glowFactor;
  final ui.Offset? bodyPosition;
  final math.Random _random;

  @override
  double get fadeSeconds => 1.6;

  /// The corner moon's size (stage units): about 7 % of the stage height.
  static const double bodySize = 64;

  /// The corner sun's size (stage units; plan lights-and-toolkit, the looks spike's K9: at the
  /// moon's size the sun variants looked alike): about 11 % of the stage height.
  static const double sunSize = 96;

  /// The least distance of the body's edge from the stage's edges.
  static const double margin = 26;

  /// The centre's distance from the stage's edges of a corner moon at its plain size.
  static const double inset = margin + bodySize / 2;

  ui.Image? _body;

  /// Where the corner body stands (stage units): its edge [margin] from the corner's edges.
  ui.Offset get bodyAt {
    if (bodyPosition case final at?) return at;
    final c = margin + bodyDrawn / 2;
    return ui.Offset(sky.right ? StageGeometry.width - c : c, c);
  }

  /// The body's drawn size (stage units).
  double get bodyDrawn => sky.sun
      ? sunSize * bodies.clamped().sunScale
      : bodySize * bodies.clamped().moonScale;

  GlowLook _scaled(GlowLook look, {double factor = 1}) {
    final b = bodies.clamped();
    final s = scaledGlow(look, glowScale);
    return GlowLook(
      kind: s.kind,
      colour: s.colour,
      reach: s.reach,
      core: s.core,
      strength: (s.strength * factor).clamp(0.0, 1.0),
      twinkleHz: s.twinkleHz * b.twinkle,
      flickerHz: s.flickerHz,
      rays: s.rays && b.rays > 0,
      rayCount: b.rays,
      droop: b.droop,
    );
  }

  @override
  Future<void> onLoad() async {
    final body = sky.sun
        ? LightSourceKind.sun
        : sky.moon
            ? LightSourceKind.moon
            : null;
    if (body != null) {
      _body = _paintBody(body);
      add(LightGlow(
        look: _scaled(
            glowFor(body,
                strength: strength, mood: mood, time: time, weather: weather),
            factor: bodies.clamped().glowOf(sun: body == LightSourceKind.sun) *
                glowFactor),
        box: ui.Rect.fromCircle(center: bodyAt, radius: bodyDrawn / 2),
        style: style,
        reduceMotion: reduceMotion,
        priority: -1,
      ));
    }
    // A few stars in the upper fifth, away from the body.
    for (var i = 0; i < sky.stars; i++) {
      ui.Offset at;
      var tries = 0;
      do {
        at = ui.Offset(120 + _random.nextDouble() * (StageGeometry.width - 240),
            30 + _random.nextDouble() * StageGeometry.height * 0.2);
      } while (++tries < 20 && (at - bodyAt).distance < 220);
      final r = (5 + _random.nextDouble() * 5) * bodies.clamped().starSize;
      add(LightGlow(
        look: _scaled(glowFor(LightSourceKind.star,
            strength: strength, mood: mood, time: time, weather: weather)),
        box: ui.Rect.fromCircle(center: at, radius: r),
        style: style,
        reduceMotion: reduceMotion,
        seed: i * 7,
      ));
    }
  }

  ui.Image _paintBody(LightSourceKind kind) {
    const s = bodySize * 2; // drawn at twice the size for a crisp edge
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final crayon = Crayon(canvas, seed: _random.nextInt(1 << 20));
    final c = const ui.Offset(s / 2, s / 2);
    final ui.Path shape;
    final ui.Color colour;
    if (kind == LightSourceKind.moon && bodies.moonFull) {
      shape = ui.Path()
        ..addOval(ui.Rect.fromCircle(center: c, radius: s * 0.42));
      colour = const ui.Color(0xFFF8F0D0);
    } else if (kind == LightSourceKind.moon) {
      final round = ui.Path()
        ..addOval(ui.Rect.fromCircle(center: c, radius: s * 0.42));
      final bite = ui.Path()
        ..addOval(ui.Rect.fromCircle(
            center: c + const ui.Offset(s * 0.2, -s * 0.1), radius: s * 0.36));
      shape = ui.Path.combine(ui.PathOperation.difference, round, bite);
      colour = const ui.Color(0xFFF6EBC0);
    } else {
      shape = ui.Path()
        ..addOval(ui.Rect.fromCircle(center: c, radius: s * 0.4));
      colour = const ui.Color(0xFFFFD54A);
    }
    canvas.drawPath(
        shape.shift(const ui.Offset(3, 4)),
        ui.Paint()
          ..color = const ui.Color(0x30000000)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 2));
    if (style == EffectStyle.paper) {
      crayon.shape(shape, colour, darker(colour, 0.4), outlineWidth: 3);
    } else {
      crayon.fill(shape, colour, spacing: 4);
      crayon.stroke(shape, darker(colour, 0.35), width: 3);
    }
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(s.toInt(), s.toInt());
    } finally {
      picture.dispose();
    }
  }

  @override
  void update(double dt) {
    if (stopping) {
      for (final glow in children.whereType<LightGlow>()) {
        if (!glow.stopping) glow.stop();
      }
    }
    fade(dt);
  }

  @override
  void onRemove() {
    _body?.dispose();
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    final body = _body;
    if (body == null || level <= 0) return;
    canvas.drawImageRect(
        body,
        ui.Offset.zero & ui.Size(body.width.toDouble(), body.height.toDouble()),
        ui.Rect.fromCircle(center: bodyAt, radius: bodyDrawn / 2),
        ui.Paint()
          ..color = ui.Color.fromRGBO(0, 0, 0, level)
          ..filterQuality = ui.FilterQuality.medium);
  }

  @override
  void renderTree(ui.Canvas canvas) {
    // The glows first (children with priority -1 behind), then the body, then the stars.
    for (final c
        in children.whereType<LightGlow>().where((g) => g.priority < 0)) {
      c.renderTree(canvas);
    }
    render(canvas);
    for (final c
        in children.whereType<LightGlow>().where((g) => g.priority >= 0)) {
      c.renderTree(canvas);
    }
  }
}
