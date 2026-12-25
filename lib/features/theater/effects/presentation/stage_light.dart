// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import 'stage_geometry.dart';
import '../domain/effect_look.dart';
import '../domain/effect_palette.dart';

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
/// drawn over everything. It adds no sun, moon or stars (plan lights-quick-wins: the stage adds
/// no sky bodies).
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
