// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../domain/light_rules.dart';
import '../domain/look_grade.dart';
import 'filter_orientation.dart';
import 'stage_geometry.dart';

/// Loads the grade shader (`shaders/stage_grade.frag`), once the filter input's orientation is
/// measured ([measureFilterFlip]); null where it can't load.
Future<ui.FragmentProgram?> loadGradeShader() async {
  try {
    await measureFilterFlip();
    return await ui.FragmentProgram.fromAsset('shaders/stage_grade.frag');
  } on Object {
    return null;
  }
}

/// A light pool the night keeps bright (stage units): around a lamp, the moon, a fire.
typedef LightPool = ({ui.Offset at, double radius, double strength});

/// The stage's light grade (plan lighting-spike, Decisions 5–7; a prototype, not mounted by the
/// stage): its children (the scenery, the effects' back layer and the figures) are drawn through
/// one image filter (`stage_grade.frag`) that darkens the night by brightness (smooth in every
/// effect style: no crayon hatching since plan lights-quick-wins), keeps up to three [pools] lit, darkens the stage around a speaker or a focus
/// ([shade]) and dims it for bad weather ([stageLevel]). The glows go over it, outside it.
///
/// Every value eases toward its target ([fadeSeconds]), so a night falls and a speaker's light
/// moves softly. Without shader filters (Skia, the widget tests) it falls back to the effects
/// spike's flat multiply and a radial shade: [usesShader] is false.
class StageGrade extends PositionComponent {
  StageGrade({this.program, this.devicePixelRatio = 1, super.children})
      : super(size: Vector2(StageGeometry.width, StageGeometry.height));

  ui.FragmentProgram? program;
  double devicePixelRatio;
  ui.FragmentShader? _shader;

  /// The night colour (ARGB) and its darkness 0..1 (0 = day or no light).
  int nightColour = 0xFF1E2A5A;
  double darknessTarget = 0;
  double _darkness = 0;

  /// 0 = flat multiply (the effects spike), 1 = fully by brightness (Decision 6).
  double curve = 0.7;

  /// The weather's brightness factor (1 = clear, [StageWeather.stage]).
  double stageLevelTarget = 1;
  double _stageLevel = 1;

  /// The lit ellipse around a speaker or a focus (stage units), or null for none; a zero-size
  /// rect darkens the whole stage evenly (the narrator).
  ui.Rect? shadeTarget;
  ui.Rect _shadeRect = ui.Rect.zero;
  double shadeDarknessTarget = 0;
  double _shadeDarkness = 0;
  double shadeSoftness = 0.5;

  /// The scene's weather and light (revision 3): saturation and contrast (1 = unchanged) and a
  /// tint (ARGB) with its amount; eased like the darkness.
  double saturationTarget = 1;
  double _saturation = 1;
  double contrastTarget = 1;
  double _contrast = 1;
  int tint = 0xFFFFFFFF;
  double tintTarget = 0;
  double _tint = 0;

  /// The looks spike's grade (plan looks-spike, items 1–5): the hue-selective saturation, the
  /// split tone and the vignette of the combined season and mood looks ([look]), and the sky
  /// region's grade of the time of day ([sky]). Their amounts ease like the darkness; the
  /// colours switch at once. Without shader filters they are left out (the fallback keeps the
  /// lighting spike's colour matrix).
  LookGrade look = LookGrade.neutral;
  SkyGrade sky = SkyGrade.none;
  double _warm = 1, _green = 1, _cool = 1, _split = 0, _vignette = 0;
  double _skyAmount = 0;

  /// Up to three pools of light (stage units).
  List<LightPool> pools = const [];

  /// Seconds to ease the darkness, the shade and the weather.
  double fadeSeconds = 1.2;

  /// Seconds for the speaker's light to move and to come and go.
  double shadeSeconds = 0.35;

  /// Whether the grade is drawn by the shader.
  bool get usesShader =>
      _program != null && ui.ImageFilter.isShaderFilterSupported;

  ui.FragmentProgram? get _program => program;

  /// The darkness now (eased).
  double get darkness => _darkness;

  /// The shade's darkness now (eased).
  double get shadeDarkness => _shadeDarkness;

  /// The weather's brightness factor now (eased).
  double get stageLevel => _stageLevel;

  /// Whether the grade changes anything now.
  bool get active => _shadeDarkness > 0.001 || _graded;

  /// Whether the grade changes anything but the shade now: only then the stage is drawn into a
  /// layer for the shader. A shade alone is a dark overlay with a lit hole, drawn over the
  /// stage in one pass (a full-stage shader layer for each frame of every line costs too much
  /// on a slow GPU, plan lights-and-toolkit).
  bool get _graded =>
      _darkness > 0.001 ||
      (_stageLevel - 1).abs() > 0.001 ||
      (_saturation - 1).abs() > 0.001 ||
      (_contrast - 1).abs() > 0.001 ||
      _tint > 0.001 ||
      (_warm - 1).abs() > 0.001 ||
      (_green - 1).abs() > 0.001 ||
      (_cool - 1).abs() > 0.001 ||
      _split > 0.001 ||
      _vignette > 0.001 ||
      _skyAmount > 0.001;

  /// The looks' amounts now (eased): the hue bands' saturation, the split tone, the vignette
  /// and the sky region's grade.
  ({
    double warm,
    double green,
    double cool,
    double split,
    double vignette,
    double sky
  }) get looks => (
        warm: _warm,
        green: _green,
        cool: _cool,
        split: _split,
        vignette: _vignette,
        sky: _skyAmount
      );

  /// The scene's saturation, contrast and tint amount now (eased).
  ({double saturation, double contrast, double tint}) get air =>
      (saturation: _saturation, contrast: _contrast, tint: _tint);

  static double _toward(double value, double target, double step) =>
      value < target
          ? math.min(target, value + step)
          : math.max(target, value - step);

  @override
  void update(double dt) {
    final step = fadeSeconds <= 0 ? 1.0 : dt / fadeSeconds;
    _darkness = _toward(_darkness, darknessTarget, step);
    _stageLevel = _toward(_stageLevel, stageLevelTarget, step);
    _saturation = _toward(_saturation, saturationTarget, step);
    _contrast = _toward(_contrast, contrastTarget, step);
    _tint = _toward(_tint, tintTarget, step);
    _warm = _toward(_warm, look.warm, step);
    _green = _toward(_green, look.green, step);
    _cool = _toward(_cool, look.cool, step);
    _split = _toward(_split, look.split, step);
    _vignette = _toward(_vignette, look.vignette, step);
    _skyAmount = _toward(_skyAmount, sky.amount, step);
    final shadeStep = shadeSeconds <= 0 ? 1.0 : dt / shadeSeconds;
    final target = shadeTarget;
    _shadeDarkness = _toward(
        _shadeDarkness, target == null ? 0 : shadeDarknessTarget, shadeStep);
    if (target != null) {
      // Between the whole stage (the narrator, an empty rect) and an ellipse the light jumps
      // and only the darkness eases: easing the rect would slide the ellipse to the corner.
      final jump = _shadeRect.isEmpty != target.isEmpty ||
          (_shadeRect.isEmpty && _shadeDarkness <= shadeStep);
      _shadeRect = jump
          ? target
          : ui.Rect.lerp(
              _shadeRect, target, math.min(1, dt / shadeSeconds * 2))!;
    }
  }

  @override
  void onRemove() {
    _shader?.dispose();
    _shader = null;
    _edge?.image.dispose();
    _edge = null;
    super.onRemove();
  }

  @override
  void renderTree(ui.Canvas canvas) {
    if (!active) {
      super.renderTree(canvas);
      return;
    }
    final rect = ui.Offset.zero & size.toSize();
    if (usesShader && !_graded) {
      super.renderTree(canvas);
      _shadeOverlay(canvas, rect);
      return;
    }
    if (usesShader) {
      final shader = _shader ??= _program!.fragmentShader();
      final scale = canvas.getTransform()[0].abs() * devicePixelRatio;
      _setUniforms(shader, scale);
      canvas.saveLayer(
          rect, ui.Paint()..imageFilter = ui.ImageFilter.shader(shader));
      super.renderTree(canvas);
      canvas.restore();
      return;
    }
    final graded = (_saturation - 1).abs() > 0.001 ||
        (_contrast - 1).abs() > 0.001 ||
        _tint > 0.001;
    if (graded) {
      canvas.saveLayer(
          rect, ui.Paint()..colorFilter = ui.ColorFilter.matrix(_airMatrix()));
    }
    super.renderTree(canvas);
    if (graded) canvas.restore();
    _fallback(canvas, rect);
  }

  void _setUniforms(ui.FragmentShader shader, double scale) {
    final count = writeUniforms(shader.setFloat, scale);
    assert(count == uniformFloats,
        'stage_grade.frag declares $uniformFloats floats, set $count');
  }

  /// Writes the shader's floats through [setFloat] in the order `stage_grade.frag` declares
  /// them, for [scale] device pixels per stage unit; returns how many it wrote.
  @visibleForTesting
  int writeUniforms(
      void Function(int index, double value) setFloat, double scale) {
    final night = ui.Color(nightColour);
    final shade = _shadeRect;
    final whole = shade.width <= 0 || shade.height <= 0;
    var i = 0;
    void set(double v) => setFloat(i++, v);
    set(StageGeometry.width * scale);
    set(StageGeometry.height * scale);
    set(night.r);
    set(night.g);
    set(night.b);
    set(_darkness);
    set(curve);
    set(_stageLevel);
    set(whole ? 0 : shade.center.dx / StageGeometry.width);
    set(whole ? 0 : shade.center.dy / StageGeometry.height);
    set(whole ? 0 : shade.width / 2 / StageGeometry.width);
    set(whole ? 0 : shade.height / 2 / StageGeometry.height);
    set(_shadeDarkness);
    set(shadeSoftness);
    for (var p = 0; p < 3; p++) {
      if (p < pools.length) {
        final pool = pools[p];
        set(pool.at.dx / StageGeometry.width);
        set(pool.at.dy / StageGeometry.height);
        set(pool.radius / StageGeometry.height);
        set(pool.strength * math.min(1, _darkness * 3));
      } else {
        set(0);
        set(0);
        set(0);
        set(0);
      }
    }
    final t = ui.Color(tint);
    set(_saturation);
    set(_contrast);
    set(0);
    set(0);
    set(t.r);
    set(t.g);
    set(t.b);
    set(_tint);
    // The looks spike's uniforms (uSel, uSplitLo, uSplitHi, uSky, uSkyShape, uVig).
    set(_warm);
    set(_green);
    set(_cool);
    set(0);
    final lo = ui.Color(look.shadows), hi = ui.Color(look.highlights);
    set(lo.r);
    set(lo.g);
    set(lo.b);
    set(_split);
    set(hi.r);
    set(hi.g);
    set(hi.b);
    set(0);
    final sc = ui.Color(sky.colour);
    set(sc.r);
    set(sc.g);
    set(sc.b);
    set(_skyAmount);
    set(sky.height);
    set(sky.softness);
    set(sky.keep);
    set(0);
    final vc = ui.Color(look.vignetteColour);
    set(_vignette);
    set(vc.r);
    set(vc.g);
    set(vc.b);
    set(filterFlip.coordinates);
    set(filterFlip.input);
    return i;
  }

  /// How many floats `stage_grade.frag` declares before its sampler, in the order
  /// [_setUniforms] sets them (a test reads the shader's source and checks the count).
  @visibleForTesting
  static const int uniformFloats = 60;

  /// The scene's air as a colour matrix (saturation, contrast, tint), for the fallback.
  List<double> _airMatrix() {
    const lr = 0.2126, lg = 0.7152, lb = 0.0722;
    const lum = [lr, lg, lb];
    final s = _saturation, c = _contrast;
    // Saturation about the luminance (row by row), then contrast about mid-grey.
    final sat = [
      for (var row = 0; row < 3; row++)
        for (var col = 0; col < 3; col++)
          (col == row ? s : 0) + (1 - s) * lum[col],
    ];
    final t = ui.Color(tint);
    final tl = math.max(0.01, lr * t.r + lg * t.g + lb * t.b);
    final k = _tint;
    final m = <double>[];
    for (var row = 0; row < 3; row++) {
      final tc = [t.r, t.g, t.b][row] / tl;
      for (var col = 0; col < 3; col++) {
        final v = sat[row * 3 + col] * c;
        // The tint: toward the tint colour at the same brightness.
        m.add(v * (1 - k) + k * tc * lum[col] * c);
      }
      m
        ..add(0)
        ..add(0.5 * (1 - c) * 255);
    }
    m.addAll(const [0, 0, 0, 1, 0]);
    return m;
  }

  /// The shade alone, as the shader draws it: black at the shade's darkness outside the lit
  /// ellipse, easing in over its softness (the shader's smoothstep); the whole stage evenly for
  /// an empty ellipse. The ellipse's edge is an image drawn once per softness (at full
  /// darkness, faded here); around it the stage is darkened with plain rectangles.
  void _shadeOverlay(ui.Canvas canvas, ui.Rect rect) {
    final darkness = _shadeDarkness.clamp(0.0, 1.0);
    final dark = ui.Paint()
      ..color = ui.Color.from(alpha: darkness, red: 0, green: 0, blue: 0);
    final shade = _shadeRect;
    if (shade.width <= 0 || shade.height <= 0) {
      canvas.drawRect(rect, dark);
      return;
    }
    final outer = 1 + math.max<double>(shadeSoftness, 0.01);
    final edge = ui.Rect.fromCenter(
        center: shade.center,
        width: shade.width * outer,
        height: shade.height * outer);
    final inside = edge.intersect(rect);
    if (inside.isEmpty) {
      canvas.drawRect(rect, dark);
      return;
    }
    // Above, below, left and right of the edge's box.
    for (final r in [
      ui.Rect.fromLTRB(rect.left, rect.top, rect.right, inside.top),
      ui.Rect.fromLTRB(rect.left, inside.bottom, rect.right, rect.bottom),
      ui.Rect.fromLTRB(rect.left, inside.top, inside.left, inside.bottom),
      ui.Rect.fromLTRB(inside.right, inside.top, rect.right, inside.bottom),
    ]) {
      if (r.width > 0 && r.height > 0) canvas.drawRect(r, dark);
    }
    final image = _shadeEdge(outer);
    canvas
      ..save()
      ..clipRect(rect)
      ..drawImageRect(
          image,
          ui.Rect.fromLTWH(
              0, 0, image.width.toDouble(), image.height.toDouble()),
          edge,
          ui.Paint()
            ..color = ui.Color.from(alpha: darkness, red: 0, green: 0, blue: 0)
            ..filterQuality = ui.FilterQuality.low)
      ..restore();
  }

  /// Draws the shade alone over [rect] as the shader path does when nothing else is graded.
  @visibleForTesting
  void paintShadeOverlay(ui.Canvas canvas, ui.Rect rect) =>
      _shadeOverlay(canvas, rect);

  ({double outer, ui.Image image})? _edge;

  /// The shade's edge at full darkness: clear inside the unit circle, black from [outer] on
  /// (radius [outer] = the image's half width), the smoothstep between in eight stops.
  ui.Image _shadeEdge(double outer) {
    final cached = _edge;
    if (cached != null && cached.outer == outer) return cached.image;
    cached?.image.dispose();
    const size = 128.0, half = size / 2;
    ui.Color black(double t) =>
        ui.Color.from(alpha: t * t * (3 - 2 * t), red: 0, green: 0, blue: 0);
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
        const ui.Rect.fromLTWH(0, 0, size, size),
        ui.Paint()
          ..shader = ui.Gradient.radial(const ui.Offset(half, half), half, [
            black(0),
            for (var i = 0; i <= 8; i++) black(i / 8),
          ], [
            0,
            for (var i = 0; i <= 8; i++) (1 + (outer - 1) * i / 8) / outer,
          ]));
    final picture = recorder.endRecording();
    try {
      final image = picture.toImageSync(size.toInt(), size.toInt());
      _edge = (outer: outer, image: image);
      return image;
    } finally {
      picture.dispose();
    }
  }

  /// The flat multiply of the effects spike, with the shade as a radial gradient and the pools
  /// cut out: what the stage shows where shader filters are missing.
  void _fallback(ui.Canvas canvas, ui.Rect rect) {
    // Inside a multiply layer: white leaves the stage as it is.
    canvas.saveLayer(rect, ui.Paint()..blendMode = ui.BlendMode.multiply);
    final night = ui.Color(nightColour);
    final k = _darkness * ((1 - curve) + curve * 0.6);
    final level = _stageLevel;
    ui.Color grey(double keep) =>
        ui.Color.from(alpha: 1, red: keep, green: keep, blue: keep);
    canvas.drawRect(
        rect,
        ui.Paint()
          ..color = ui.Color.from(
              alpha: 1,
              red: (1 - k + k * night.r) * level,
              green: (1 - k + k * night.g) * level,
              blue: (1 - k + k * night.b) * level));
    for (final pool in pools) {
      final strength =
          (pool.strength * math.min(1, _darkness * 3)).clamp(0.0, 1.0);
      canvas.drawCircle(
          pool.at,
          pool.radius,
          ui.Paint()
            ..shader = ui.Gradient.radial(pool.at, pool.radius, [
              ui.Color.fromRGBO(255, 255, 255, strength),
              ui.Color.fromRGBO(255, 255, 255, strength),
              const ui.Color(0x00FFFFFF),
            ], const [
              0,
              0.35,
              1
            ]));
    }
    if (_shadeDarkness > 0) {
      final keep = 1 - _shadeDarkness.clamp(0.0, 1.0);
      final shade = _shadeRect;
      final paint = ui.Paint()..blendMode = ui.BlendMode.multiply;
      if (shade.width <= 0 || shade.height <= 0) {
        canvas.drawRect(rect, paint..color = grey(keep));
      } else {
        final r = shade.longestSide / 2;
        canvas.drawRect(
            rect,
            paint
              ..shader =
                  ui.Gradient.radial(shade.center, r * (1 + shadeSoftness), [
                grey(1),
                grey(1),
                grey(keep),
              ], [
                0,
                1 / (1 + shadeSoftness),
                1
              ]));
      }
    }
    canvas.restore();
  }
}
