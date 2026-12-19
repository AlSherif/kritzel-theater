// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/core/crayon.dart';

import 'stage_geometry.dart';
import '../domain/effect_look.dart';
import '../domain/effect_palette.dart';
import 'paper_shapes.dart';

/// Something on the stage that fades in when it starts and fades out when it is stopped, then
/// removes itself.
mixin Fading on Component {
  /// 0..1, how far it has faded in.
  double level = 0;
  bool _stopping = false;

  /// Seconds to fade in and out.
  double get fadeSeconds;

  /// Whether it is fading out.
  bool get stopping => _stopping;

  /// Fades out, then removes itself.
  void stop() => _stopping = true;

  /// Advances the fade; false once it has faded out and is removed.
  bool fade(double dt) {
    final step = fadeSeconds <= 0 ? 1.0 : dt / fadeSeconds;
    if (_stopping) {
      level = math.max(0, level - step);
      if (level <= 0) {
        removeFromParent();
        return false;
      }
    } else {
      level = math.min(1, level + step);
    }
    return true;
  }
}

/// A colour wash over the whole stage, multiplied over what is below (a rain sky, a winter
/// light): [colour] at [strength] when fully faded in.
class StageTint extends PositionComponent with Fading {
  StageTint({
    required this.colour,
    required this.strength,
    this.fadeSeconds = 1.2,
    this.blendMode = ui.BlendMode.multiply,
    super.priority,
  }) : super(size: Vector2(StageGeometry.width, StageGeometry.height));

  final int colour;
  final double strength;
  @override
  final double fadeSeconds;
  final ui.BlendMode blendMode;

  @override
  void update(double dt) => fade(dt);

  @override
  void render(ui.Canvas canvas) {
    final t = strength * level;
    if (t <= 0) return;
    final washed = blendMode == ui.BlendMode.multiply
        ? ui.Color(mixArgb(0xFFFFFFFF, colour, t))
        : ui.Color(colour).withValues(alpha: t);
    canvas.drawRect(
        ui.Offset.zero & size.toSize(),
        ui.Paint()
          ..color = washed
          ..blendMode = blendMode);
  }
}

/// A light over the stage ([EffectKind.night], [EffectKind.day], [EffectKind.light]): the tint,
/// drawn over everything. The sky cut-outs (moon, stars, sun) are a separate [SkyCutouts] the
/// host puts behind the figures.
///
/// - night: the stage multiplied toward the night colour;
/// - light (a lamp or a spot): the same darkness with a soft pool of warm light around
///   [EffectLook.at] (default: upper middle);
/// - day: a soft warm wash (screen), which also lifts a night that fades out under it.
///
/// [EffectStyle.paper]: a flat tint. [EffectStyle.crayon]: the darkness hatched by the
/// `paper_light.frag` shader ([program]); without a program it falls back to the flat tint
/// ([usesShader] false).
class StageLight extends PositionComponent with Fading {
  StageLight({
    required this.look,
    this.program,
    this.devicePixelRatio = 1,
    super.priority,
  }) : super(size: Vector2(StageGeometry.width, StageGeometry.height)) {
    final palette = look.palette.isEmpty
        ? effectPalette(look.kind, const [], mood: look.mood)
        : look.palette;
    _colour = palette.first;
    _second = palette.length > 1 ? palette[1] : FallbackColours.cream;
    final shader =
        look.style == EffectStyle.crayon && look.kind != EffectKind.day
            ? program?.fragmentShader()
            : null;
    _shader = shader;
  }

  final EffectLook look;
  final ui.FragmentProgram? program;

  /// Device pixels per logical pixel (the shader keeps its strokes' size with it).
  final double devicePixelRatio;

  late final int _colour, _second;
  ui.FragmentShader? _shader;

  /// Whether the darkness is drawn by the shader.
  bool get usesShader => _shader != null;

  /// How dark the night or the lamp's surroundings get (0..1), from the intensity and the mood.
  double get darkness =>
      (0.35 + 0.4 * look.intensity) * (1 + look.mood.darken * 0.6);

  @override
  double get fadeSeconds => 1.6 / look.pace;

  /// The light pool's centre (stage units).
  ui.Offset get pool => ui.Offset((look.at?.x ?? 0.5) * StageGeometry.width,
      (look.at?.y ?? 0.3) * StageGeometry.height);

  /// The light pool's radius (stage units): wider at a higher intensity.
  double get poolRadius =>
      StageGeometry.height * (0.35 + 0.25 * look.intensity);

  @override
  void update(double dt) => fade(dt);

  @override
  void onRemove() {
    _shader?.dispose();
    _shader = null;
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    if (level <= 0) return;
    final rect = ui.Offset.zero & size.toSize();
    if (look.kind == EffectKind.day) {
      canvas.drawRect(
          rect,
          ui.Paint()
            ..color = ui.Color(_colour)
                .withValues(alpha: (0.1 + 0.12 * look.intensity) * level)
            ..blendMode = ui.BlendMode.screen);
      return;
    }
    final lamp = look.kind == EffectKind.light;
    final darkness = math.min(0.9, this.darkness);
    final ui.Paint fill;
    if (_shader case final shader?) {
      final unit = canvas.getTransform()[0].abs() * devicePixelRatio;
      final c = ui.Color(_colour);
      shader
        ..setFloat(0, unit)
        ..setFloat(1, c.r)
        ..setFloat(2, c.g)
        ..setFloat(3, c.b)
        ..setFloat(4, darkness)
        ..setFloat(5, level);
      fill = ui.Paint()..shader = shader;
    } else {
      fill = ui.Paint()
        ..color = ui.Color(mixArgb(0xFFFFFFFF, _colour, darkness * level));
    }
    if (!lamp) {
      canvas.drawRect(rect, fill..blendMode = ui.BlendMode.multiply);
      return;
    }
    // The lamp: the darkness with its pool cut out (white is unchanged under multiply), then a
    // warm glow in the pool.
    canvas.saveLayer(rect, ui.Paint()..blendMode = ui.BlendMode.multiply);
    canvas.drawRect(rect, fill);
    canvas.drawRect(
        rect,
        ui.Paint()
          ..shader = ui.Gradient.radial(pool, poolRadius, const [
            ui.Color(0xFFFFFFFF),
            ui.Color(0xFFFFFFFF),
            ui.Color(0x00FFFFFF),
          ], const [
            0,
            0.45,
            1
          ]));
    canvas.restore();
    canvas.drawRect(
        rect,
        ui.Paint()
          ..shader = ui.Gradient.radial(pool, poolRadius * 0.8, [
            ui.Color(_second).withValues(alpha: 0.35 * level),
            ui.Color(_second).withValues(alpha: 0),
          ])
          ..blendMode = ui.BlendMode.screen);
  }
}

/// The sky cut-outs of a light, drawn behind the figures: a paper moon and a few stars for
/// night, a paper sun with crayon rays for day; nothing for a lamp. They twinkle and turn slowly
/// (in steps for the paper style), and stand still under [reduceMotion].
class SkyCutouts extends PositionComponent with Fading {
  SkyCutouts({
    required this.look,
    this.reduceMotion = false,
    int seed = 0,
    super.priority,
  })  : _random = math.Random(seed),
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  final EffectLook look;
  final bool reduceMotion;
  final math.Random _random;

  ui.Image? _body;
  PaperAtlas? _stars;
  final List<({ui.Offset at, double size, double phase})> _starSpots = [];
  double _clock = 0;
  double _shownClock = 0;

  /// Number of stars at night (a few: they are not particles).
  int get starCount => _starSpots.length;

  @override
  double get fadeSeconds => 1.6 / look.pace;

  /// Where the moon or the sun stands (stage units).
  ui.Offset get bodyAt => switch (look.kind) {
        EffectKind.day => const ui.Offset(230, 170),
        _ => const ui.Offset(1360, 160),
      };

  static const double bodySize = 190;

  @override
  Future<void> onLoad() async {
    final palette = look.palette.isEmpty
        ? effectPalette(look.kind, const [], mood: look.mood)
        : look.palette;
    switch (look.kind) {
      case EffectKind.night:
        final moon = palette.length > 1 ? palette[1] : FallbackColours.moon;
        _body = _cutout(bodySize, (crayon, canvas, s) {
          final round = ui.Path()
            ..addOval(ui.Rect.fromCircle(
                center: ui.Offset(s / 2, s / 2), radius: s * 0.4));
          final bite = ui.Path()
            ..addOval(ui.Rect.fromCircle(
                center: ui.Offset(s * 0.68, s * 0.4), radius: s * 0.34));
          final crescent =
              ui.Path.combine(ui.PathOperation.difference, round, bite);
          _shadow(canvas, crescent);
          if (look.style == EffectStyle.paper) {
            crayon.shape(crescent, ui.Color(moon), darker(ui.Color(moon), 0.45),
                outlineWidth: 3);
          } else {
            crayon.stroke(crescent, ui.Color(moon), width: 6);
            crayon.stroke(crescent, darker(ui.Color(moon), 0.4), width: 2);
          }
        });
        _stars = PaperAtlas.build(
            shapes: const [PaperShape.star],
            palette: [moon],
            style: look.style,
            seed: _random.nextInt(1 << 20));
        final count = (5 + 7 * look.intensity).round();
        for (var i = 0; i < count; i++) {
          _starSpots.add((
            at: ui.Offset(80 + _random.nextDouble() * 1440,
                40 + _random.nextDouble() * 300),
            size: 18 + _random.nextDouble() * 18,
            phase: _random.nextDouble() * math.pi * 2,
          ));
        }
      case EffectKind.day:
        final sun = palette.first;
        _body = _cutout(bodySize * 1.5, (crayon, canvas, s) {
          final c = ui.Offset(s / 2, s / 2);
          final rays = ui.Path();
          for (var i = 0; i < 11; i++) {
            final a = i * 2 * math.pi / 11 + _random.nextDouble() * 0.15;
            final inner = s * 0.29,
                outer = s * (0.44 + _random.nextDouble() * 0.04);
            rays.addPolygon([
              c + ui.Offset(math.cos(a - 0.12), math.sin(a - 0.12)) * inner,
              c + ui.Offset(math.cos(a), math.sin(a)) * outer,
              c + ui.Offset(math.cos(a + 0.12), math.sin(a + 0.12)) * inner,
            ], true);
          }
          final disc = ui.Path()
            ..addOval(ui.Rect.fromCircle(center: c, radius: s * 0.27));
          final edge = darker(ui.Color(sun), 0.35);
          if (look.style == EffectStyle.paper) {
            _shadow(canvas, rays);
            crayon.shape(rays, ui.Color(sun), edge, outlineWidth: 2.5);
            _shadow(canvas, disc);
            crayon.shape(disc, ui.Color(sun), edge, outlineWidth: 3);
          } else {
            for (var i = 0; i < 11; i++) {
              final a = i * 2 * math.pi / 11;
              crayon.line([
                c + ui.Offset(math.cos(a), math.sin(a)) * s * 0.31,
                c + ui.Offset(math.cos(a), math.sin(a)) * s * 0.46,
              ], ui.Color(sun), width: 6);
            }
            crayon.fill(disc, ui.Color(sun), spacing: 5);
            crayon.stroke(disc, edge, width: 3);
          }
        });
      default:
        break;
    }
  }

  static void _shadow(ui.Canvas canvas, ui.Path path) => canvas.drawPath(
      path.shift(const ui.Offset(4, 6)),
      ui.Paint()
        ..color = const ui.Color(0x30000000)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 3));

  ui.Image _cutout(double size,
      void Function(Crayon crayon, ui.Canvas canvas, double s) paint) {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    paint(Crayon(canvas, seed: _random.nextInt(1 << 20)), canvas, size);
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(size.ceil(), size.ceil());
    } finally {
      picture.dispose();
    }
  }

  @override
  void onRemove() {
    _body?.dispose();
    _stars?.dispose();
    super.onRemove();
  }

  @override
  void update(double dt) {
    if (!fade(dt)) return;
    _clock += dt;
    // The paper style moves in steps of 1/12 s, like the particles.
    if (look.style == EffectStyle.crayon || _clock - _shownClock >= 1 / 12) {
      _shownClock = _clock;
    }
  }

  @override
  void render(ui.Canvas canvas) {
    if (level <= 0) return;
    final t = reduceMotion ? 0.0 : _shownClock * look.pace;
    // The body rises a little into place while it fades in.
    if (_body case final body?) {
      final rise = reduceMotion ? 0.0 : (1 - level) * 60;
      final turn =
          look.kind == EffectKind.day ? t * 0.15 : math.sin(t * 0.8) * 0.05;
      canvas
        ..save()
        ..translate(bodyAt.dx, bodyAt.dy + rise)
        ..rotate(turn)
        ..translate(-body.width / 2, -body.height / 2)
        ..drawImage(body, ui.Offset.zero,
            ui.Paint()..color = ui.Color.fromRGBO(0, 0, 0, level))
        ..restore();
    }
    if (_stars case final stars?) {
      for (final (i, star) in _starSpots.indexed) {
        // A slow twinkle (0.3 Hz), never a flicker.
        final twinkle =
            reduceMotion ? 1.0 : 0.75 + 0.25 * math.sin(star.phase + t * 1.9);
        final s = star.size;
        canvas.drawImageRect(
            stars.image,
            stars.cell(PaperShape.star, 0, i),
            ui.Rect.fromCenter(center: star.at, width: s, height: s),
            ui.Paint()..color = ui.Color.fromRGBO(0, 0, 0, level * twinkle));
      }
    }
  }
}
