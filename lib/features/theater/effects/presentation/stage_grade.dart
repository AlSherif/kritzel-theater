// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../domain/light_rig.dart';
import '../domain/look_grade.dart';
import '../domain/indoors.dart' show indoorAmbient;
import '../domain/light_share.dart';
import '../domain/practical_choice.dart' show isPointPractical, practicalShare;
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

/// A light pool the dark keeps lit (stage units): around a lamp, a fire, a lit figure. Played as
/// a white practical of the rig (plan light-rig, Decision 10), as strong as the scene is dark.
typedef LightPool = ({ui.Offset at, double radius, double strength});

/// The stage's light (plan light-rig, ADR-0036; before it the lighting spike's grade): its
/// children (the scenery, the effects' back layer and the figures) are drawn through one image
/// filter (`stage_grade.frag`) that lights them with the scene's [rig] (the picture multiplied
/// by the ambient pair, the key from its side and the practicals; the weather's saturation,
/// contrast, sky band and fog; the edge glow at the key's side), grades them with the season's
/// and the mood look's colours ([look]), keeps up to [LightRig.maxPracticals] [pools] lit in the
/// dark and darkens the stage around a speaker or a focus ([shadeTarget]). The glows go over it,
/// outside it. "0..1 of the picture" is measured in [picture], the stage opening.
///
/// The rig eases toward its target over [fadeSeconds] ([mixRigs]; the scene look layer drives
/// its own fades with 0); the look's amounts ease the same way and a speaker's light moves
/// softly. Without shader filters (Skia, the widget tests) it falls back to a flat multiply by
/// the ambient's mean and the key at the middle, the practicals and pools added, and a radial
/// shade: [usesShader] is false.
class StageGrade extends PositionComponent {
  StageGrade({this.program, this.devicePixelRatio = 1, super.children})
      : super(size: Vector2(StageGeometry.width, StageGeometry.height));

  ui.FragmentProgram? program;
  double devicePixelRatio;
  ui.FragmentShader? _shader;

  LightRig _rigFrom = LightRig.asDrawn;
  LightRig _rigTo = LightRig.asDrawn;
  LightRig _rig = LightRig.asDrawn;
  double _rigT = 1;

  /// The scene's light rig to show ([LightRig.asDrawn]: the picture as drawn); a new one eases
  /// in over [fadeSeconds] (at once for 0).
  LightRig get rig => _rigTo;
  set rig(LightRig target) {
    if (target == _rigTo) return;
    _rigFrom = _rig;
    _rigTo = target;
    _rigT = fadeSeconds <= 0 ? 1 : 0;
    if (_rigT >= 1) _rig = target;
  }

  /// The rig shown now (eased), with the light of a drawn moon ([drawnMoon]), a light effect's
  /// key ([keyEffect]) or the key's arc from a drawn sun or moon ([drawnArc]) in place of its
  /// key's (plan light-sources-and-shapes): what
  /// the shader, the figures' light, the cast shadows and the probe read.
  LightRig get shownRig {
    var r = withDrawnMoon(_rig, drawnMoon);
    // A room (plan light-sources-and-shapes, "Rooms"): no sun or moon key, no edge glow, the
    // ambient at 85 %.
    if (indoors && !r.isAsDrawn) {
      r = r.copyWith(
          key: KeyLight.none,
          glowStrength: 0,
          sky: _scaled(r.sky, indoorAmbient),
          ground: _scaled(r.ground, indoorAmbient));
    }
    var key = r.key;
    if (keyEffect case final effect?) {
      key = effect;
    } else if (drawnArc case final arc? when key.strength > 0) {
      key = key.copyWith(arc: arc);
    }
    return identical(key, r.key) ? r : r.copyWith(key: key);
  }

  /// Whether the scene plays in a room by its setting (plan light-sources-and-shapes; the
  /// times `darkRoom` and `pitchBlack` are rooms by themselves and keep their rig).
  bool indoors = false;

  static int _scaled(int argb, double f) {
    final c = ui.Color(argb);
    return ui.Color.from(alpha: 1, red: c.r * f, green: c.g * f, blue: c.b * f)
        .toARGB32();
  }

  /// A light effect's key (a `side` light, `light:sun`, `light:moon`; plan
  /// light-sources-and-shapes): it replaces the rig's key while it plays; null: none.
  KeyLight? keyEffect;

  /// The key's arc from a drawn sun or moon (degrees; null: the time's): the drawn body is the
  /// key's place (plan light-sources-and-shapes, "Drawn lights").
  double? drawnArc;

  /// The drawn moon that shines on the stage now; null: none. It is the key of a time without
  /// one of its own ([withDrawnMoon]).
  ShiningMoon? drawnMoon;

  /// The key outside now: the scene's time's own, or a drawn moon's. In a room, whose own stage
  /// has no key, it is what its windows let in.
  KeyLight get outsideKey => withDrawnMoon(_rigTo, drawnMoon).key;

  /// The time's own key now (eased), without a drawn moon or a light effect.
  KeyLight get timeKey => _rig.key;

  /// Whether the key shown is a drawn moon's in a time without one of its own.
  bool get litByDrawnMoon =>
      keyEffect == null && !identical(withDrawnMoon(_rig, drawnMoon), _rig);

  /// The stage's own practicals now (the stage's fractions; plan light-sources-and-shapes): the
  /// light effects', the drawn lights', `lightOn`'s spot, chosen by the drawn lights (at most
  /// [LightRig.maxPracticals]); the rig's point practicals take its darkness's reach.
  List<Practical> lights = const [];

  /// What the light washes lift the ambient pair by (factors per channel, 1 = none; plan
  /// light-sources-and-shapes: a `wash` light multiplies the ambient).
  ({double r, double g, double b}) skyLift = noLift, groundLift = noLift;

  /// No lift.
  static const ({double r, double g, double b}) noLift = (r: 1, g: 1, b: 1);

  /// A lightning light's flash now (0..1, added to the ambient in [flashColour]).
  double flash = 0;
  int flashColour = 0xFFDCE6FF;

  /// A storm bolt's flash now (plan weather-renderers: the forked bolt lights the stage through
  /// the rig), added to [flash].
  double boltFlash = 0;

  /// Both flashes together (0..1).
  double get totalFlash => (flash + boltFlash).clamp(0.0, 1.0);

  /// The darker top of the sky a clouds effect asks for (0..1; plan weather-renderers: the
  /// stage draws no clouds): the larger of it and the rig's band plays.
  double cloudBand = 0;

  /// The fog veil a fog effect asks for (0..1; plan weather-renderers): the larger of it and the
  /// rig's veil plays.
  double effectFog = 0;

  /// The fog veil drawn now: the rig's, or the fog effect's where it is thicker (its colour the
  /// rig's, else a pale grey that darkens with the night).
  ({double top, double bottom, int colour}) get fogVeil {
    final rig = shownRig;
    final top = math.max(rig.fogTop, 0.42 * effectFog);
    final bottom = math.max(rig.fogBottom, 0.16 * effectFog);
    final own = rig.fogTop > 0.001 || rig.fogBottom > 0.001;
    return (
      top: top,
      bottom: bottom,
      colour: own ? rig.fog : lerpArgb(0xFFDADFE4, 0xFF7D879C, rig.darkness),
    );
  }

  /// The picture's rectangle on the stage (stage units): the stage opening, where the ambient's
  /// top and bottom, the key's side and the edge glow are measured.
  ui.Rect picture =
      const ui.Rect.fromLTWH(0, 0, StageGeometry.width, StageGeometry.height);

  /// The lit ellipse around a speaker or a focus (stage units), or null for none; a zero-size
  /// rect darkens the whole stage evenly (the narrator).
  ui.Rect? shadeTarget;
  ui.Rect _shadeRect = ui.Rect.zero;
  double shadeDarknessTarget = 0;
  double _shadeDarkness = 0;
  double shadeSoftness = 0.5;

  /// The season's and the mood look's colours (plan looks-spike, items 1–5; after the rig since
  /// plan light-rig, Decision 8): saturation, contrast, level and tint, the hue-selective
  /// saturation, the split tone and the vignette. Their amounts ease like the rig; the colours
  /// switch at once. Without shader filters only the saturation, contrast, level and tint play.
  LookGrade look = LookGrade.neutral;
  double _saturation = 1, _contrast = 1, _level = 1, _tint = 0;
  double _warm = 1, _green = 1, _cool = 1, _split = 0, _vignette = 0;

  /// Up to [LightRig.maxPracticals] pools of light (stage units).
  List<LightPool> pools = const [];

  /// Seconds to ease the rig, the look and the shade's darkness.
  double fadeSeconds = 1.2;

  /// Seconds for the speaker's light to move and to come and go.
  double shadeSeconds = 0.35;

  /// Whether the grade is drawn by the shader.
  bool get usesShader =>
      _program != null && ui.ImageFilter.isShaderFilterSupported;

  ui.FragmentProgram? get _program => program;

  /// How dark the stage is now (the shown rig's [LightRig.darkness], 0..1).
  double get darkness => _rig.darkness;

  /// How dark the stage becomes (the target rig's).
  double get darknessTarget => _rigTo.darkness;

  /// The shade's darkness now (eased).
  double get shadeDarkness => _shadeDarkness;

  /// Whether the grade changes anything now.
  bool get active => _shadeDarkness > 0.001 || _graded;

  /// Whether the grade changes anything but the shade now: only then the stage is drawn into a
  /// layer for the shader. A shade alone is a dark overlay with a lit hole, drawn over the
  /// stage in one pass (a full-stage shader layer for each frame of every line costs too much
  /// on a slow GPU, plan lights-and-toolkit).
  bool get _graded =>
      !_rig.isAsDrawn ||
      indoors ||
      keyEffect != null ||
      lights.any((p) => p.strength > 0.001) ||
      skyLift != noLift ||
      groundLift != noLift ||
      totalFlash > 0.001 ||
      cloudBand > 0.001 ||
      effectFog > 0.001 ||
      _litPools ||
      (_saturation - 1).abs() > 0.001 ||
      (_contrast - 1).abs() > 0.001 ||
      (_level - 1).abs() > 0.001 ||
      _tint > 0.001 ||
      (_warm - 1).abs() > 0.001 ||
      (_green - 1).abs() > 0.001 ||
      (_cool - 1).abs() > 0.001 ||
      _split > 0.001 ||
      _vignette > 0.001;

  bool get _litPools => pools.isNotEmpty && _poolLevel > 0.001;

  /// How strongly the pools light now (0..1; [practicals] scales them by it).
  double get poolLevel => _poolLevel;

  /// The most practicals drawn (the detail level's budget, which `StageLights` chooses by;
  /// at most [LightRig.maxPracticals]).
  int practicalBudget = LightRig.maxPracticals;

  /// How strongly the pools light now: as strong as the stage is dark (by day a lamp's pool
  /// changes nothing), the old grade's rule.
  double get _poolLevel => math.min(1.0, _rig.darkness * 3);

  /// The look's amounts now (eased): the hue bands' saturation, the split tone and the vignette.
  ({double warm, double green, double cool, double split, double vignette})
      get looks => (
            warm: _warm,
            green: _green,
            cool: _cool,
            split: _split,
            vignette: _vignette
          );

  /// The saturation and contrast now (the rig's times the look's), the look's tint amount and
  /// level (eased).
  ({double saturation, double contrast, double tint, double level}) get air => (
        saturation: _rig.saturation * _saturation,
        contrast: _rig.contrast * _contrast,
        tint: _tint,
        level: _level,
      );

  /// The practicals the shader draws now (stage fractions): the rig's own (in the picture's
  /// fractions) and the pools, the strongest first, at most [LightRig.maxPracticals].
  List<Practical> get practicals {
    final w = StageGeometry.width, h = StageGeometry.height;
    final level = _poolLevel;
    // In the dark a point practical reaches less far (plan light-sources-and-shapes: pitch
    // black's reach 0.7); spots keep their size.
    final reach = _rig.dark.reach;
    double r(Practical p, double radius) =>
        isPointPractical(p) ? radius * reach : radius;
    final all = <Practical>[
      for (final p in _rig.practicals)
        Practical(
          x: (picture.left + p.x * picture.width) / w,
          y: (picture.top + p.y * picture.height) / h,
          rx: r(p, p.rx),
          ry: r(p, p.ry),
          colour: p.colour,
          strength: p.strength,
          inner: p.inner,
        ),
      for (final p in lights)
        if (p.strength > 0.001)
          Practical(
            x: p.x,
            y: p.y,
            rx: r(p, p.rx),
            ry: r(p, p.ry),
            colour: p.colour,
            strength: p.strength.clamp(0.0, 1.0),
            inner: p.inner,
          ),
      if (level > 0.001)
        for (final pool in pools)
          Practical(
            x: pool.at.dx / w,
            y: pool.at.dy / h,
            rx: pool.radius / h * reach,
            ry: pool.radius / h * reach,
            strength: (pool.strength * level).clamp(0.0, 1.0),
          ),
    ]..sort((a, b) => b.strength.compareTo(a.strength));
    return all.take(math.min(practicalBudget, LightRig.maxPracticals)).toList();
  }

  static double _toward(double value, double target, double step) =>
      value < target
          ? math.min(target, value + step)
          : math.max(target, value - step);

  @override
  void update(double dt) {
    final step = fadeSeconds <= 0 ? 1.0 : dt / fadeSeconds;
    if (_rigT < 1) {
      _rigT = math.min(1, _rigT + step);
      _rig = _rigT >= 1 ? _rigTo : mixRigs(_rigFrom, _rigTo, _rigT);
    }
    _saturation = _toward(_saturation, look.saturation, step);
    _contrast = _toward(_contrast, look.contrast, step);
    _level = _toward(_level, look.level, step);
    _tint = _toward(_tint, look.tintAmount, step);
    _warm = _toward(_warm, look.warm, step);
    _green = _toward(_green, look.green, step);
    _cool = _toward(_cool, look.cool, step);
    _split = _toward(_split, look.split, step);
    _vignette = _toward(_vignette, look.vignette, step);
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
    final a = air;
    final graded = (a.saturation - 1).abs() > 0.001 ||
        (a.contrast - 1).abs() > 0.001 ||
        a.tint > 0.001;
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
    final rig = shownRig;
    final shade = _shadeRect;
    final whole = shade.width <= 0 || shade.height <= 0;
    final w = StageGeometry.width, h = StageGeometry.height;
    var i = 0;
    void set(double v) => setFloat(i++, v);
    void rgb(int argb, [double times = 1]) {
      final c = ui.Color(argb);
      set(c.r * times);
      set(c.g * times);
      set(c.b * times);
    }

    set(w * scale);
    set(h * scale);
    // uRect
    set(picture.left / w);
    set(picture.top / h);
    set(picture.right / w);
    set(picture.bottom / h);
    // uSkyAmb (a: the look's level), uGroundAmb: lifted by the light washes, a flash added
    final f = ui.Color(flashColour);
    final fl = totalFlash;
    void ambient(int argb, ({double r, double g, double b}) lift) {
      final c = ui.Color(argb);
      set(c.r * lift.r + f.r * fl);
      set(c.g * lift.g + f.g * fl);
      set(c.b * lift.b + f.b * fl);
    }

    ambient(rig.sky, skyLift);
    set(_level);
    ambient(rig.ground, groundLift);
    set(0);
    // uKey: rgb × the strength it shines with, cos of the arc
    final arc = rig.key.arc * math.pi / 180;
    rgb(rig.key.colour, rig.key.shining);
    set(math.cos(arc));
    // uGlow, uGlowAt
    final glow = rig.glow;
    rgb(glow ?? 0xFF000000, glow == null ? 0 : rig.glowStrength);
    set(rig.glowReach);
    final from = rig.glowAt ?? glowFrom(rig.key.arc);
    set(from.x);
    set(from.y);
    // Round a place, or a wide band from the key's side.
    set(rig.glowAt == null
        ? 0.7
        : rig.glowReach * picture.width / math.max(1, picture.height));
    set(0);
    // uP0…uP5, uC0…uC5
    final lit = practicals;
    for (var p = 0; p < LightRig.maxPracticals; p++) {
      if (p < lit.length) {
        set(lit[p].x);
        set(lit[p].y);
        set(lit[p].rx);
        set(lit[p].ry);
      } else {
        set(0);
        set(0);
        set(0);
        set(0);
      }
    }
    for (var p = 0; p < LightRig.maxPracticals; p++) {
      if (p < lit.length) {
        final hue = lightHueSquared(lit[p].colour);
        set(hue.r * lit[p].strength);
        set(hue.g * lit[p].strength);
        set(hue.b * lit[p].strength);
        set(lit[p].inner);
      } else {
        set(0);
        set(0);
        set(0);
        set(0);
      }
    }
    // uAir, uTint
    final a = air;
    set(a.saturation);
    set(a.contrast);
    set(0);
    set(0);
    rgb(look.tint);
    set(_tint);
    // uBand, uFog
    final veil = fogVeil;
    set(math.max(rig.skyBand, cloudBand));
    set(veil.top);
    set(veil.bottom);
    set(0);
    rgb(veil.colour);
    set(0);
    // uShade, uShadeAmt
    set(whole ? 0 : shade.center.dx / w);
    set(whole ? 0 : shade.center.dy / h);
    set(whole ? 0 : shade.width / 2 / w);
    set(whole ? 0 : shade.height / 2 / h);
    set(_shadeDarkness);
    set(shadeSoftness);
    // uSel, uSplitLo, uSplitHi, uVig
    set(_warm);
    set(_green);
    set(_cool);
    set(0);
    rgb(look.shadows);
    set(_split);
    rgb(look.highlights);
    set(0);
    set(_vignette);
    rgb(look.vignetteColour);
    // uDark: the point practicals' falloff in the dark (plan light-sources-and-shapes)
    set(rig.practicalFalloff);
    set(0);
    set(0);
    set(0);
    set(filterFlip.coordinates);
    set(filterFlip.input);
    return i;
  }

  /// How many floats `stage_grade.frag` declares before its sampler, in the order
  /// [_setUniforms] sets them (a test reads the shader's source and checks the count).
  @visibleForTesting
  static const int uniformFloats = 118;

  /// The saturation, contrast and tint as a colour matrix, for the fallback.
  List<double> _airMatrix() {
    const lr = 0.2126, lg = 0.7152, lb = 0.0722;
    const lum = [lr, lg, lb];
    final a = air;
    final s = a.saturation, c = a.contrast;
    // Saturation about the luminance (row by row), then contrast about mid-grey.
    final sat = [
      for (var row = 0; row < 3; row++)
        for (var col = 0; col < 3; col++)
          (col == row ? s : 0) + (1 - s) * lum[col],
    ];
    final t = ui.Color(look.tint);
    final tl = math.max(0.01, lr * t.r + lg * t.g + lb * t.b);
    final k = a.tint;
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

  /// Where along a practical's radius the fallback's gradient reads its share.
  static const List<double> _shareStops = [
    0,
    0.1,
    0.2,
    0.35,
    0.5,
    0.65,
    0.8,
    1
  ];

  /// The light without shader filters: inside a multiply layer the ambient's mean plus the key
  /// at the picture's middle (times the look's level), then each practical and pool as a soft
  /// disc of its colour that takes its share of it, as the shader does ([practicalShare],
  /// [sharedLight]; without the shader's hot core, and of two colours the later one counts more);
  /// then the fog veil and the edge glow over it, and the shade as a radial gradient.
  void _fallback(ui.Canvas canvas, ui.Rect rect) {
    final rig = shownRig;
    final fl = totalFlash;
    final fc = ui.Color(flashColour);
    canvas.saveLayer(rect, ui.Paint()..blendMode = ui.BlendMode.multiply);
    ui.Color grey(double keep) =>
        ui.Color.from(alpha: 1, red: keep, green: keep, blue: keep);
    final sky = ui.Color(rig.sky), ground = ui.Color(rig.ground);
    final key = ui.Color(rig.key.colour);
    final k = rig.key.shining * sideFalloff(rig.key.arc, 0.5);
    double ch(double s, double g, double kc, double sl, double gl, double fc) =>
        (((s * sl + g * gl) / 2 + kc * k + fc * fl) * _level).clamp(0.0, 1.0);
    canvas.drawRect(
        rect,
        ui.Paint()
          ..color = ui.Color.from(
              alpha: 1,
              red: ch(sky.r, ground.r, key.r, skyLift.r, groundLift.r, fc.r),
              green: ch(sky.g, ground.g, key.g, skyLift.g, groundLift.g, fc.g),
              blue: ch(sky.b, ground.b, key.b, skyLift.b, groundLift.b, fc.b)));
    // How dark the place is: at night a light takes its share of the dark, by day it only tints
    // (the shader's `DAY_TINT`).
    final dark = ((0.9 - rig.ambientLuminance - k) / 0.5).clamp(0.0, 1.0);
    for (final p in practicals) {
      final at =
          ui.Offset(p.x * StageGeometry.width, p.y * StageGeometry.height);
      final radius = math.max(p.rx, p.ry) * StageGeometry.height;
      ui.Color at01(double r) {
        final share = practicalShare(p, r, falloff: rig.practicalFalloff);
        final c = sharedLight(p.colour, share, dark: rig.practicalFalloff > 0);
        return ui.Color.from(
            alpha:
                share * dark + LightShare.dayTint * share * share * (1 - dark),
            red: c.r,
            green: c.g,
            blue: c.b);
      }

      canvas.drawCircle(
          at,
          radius,
          ui.Paint()
            ..shader = ui.Gradient.radial(at, radius,
                [for (final r in _shareStops) at01(r)], _shareStops));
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
    final veil = fogVeil;
    if (veil.top > 0.001 || veil.bottom > 0.001) {
      final fog = ui.Color(veil.colour);
      canvas.drawRect(
          picture,
          ui.Paint()
            ..shader =
                ui.Gradient.linear(picture.topCenter, picture.bottomCenter, [
              fog.withValues(alpha: veil.top.clamp(0.0, 1.0)),
              fog.withValues(alpha: veil.bottom.clamp(0.0, 1.0)),
            ]));
    }
    if (rig.glow case final glow? when rig.glowStrength > 0.001) {
      final from = rig.glowAt ?? glowFrom(rig.key.arc);
      final at = ui.Offset(picture.left + from.x * picture.width,
          picture.top + from.y * picture.height);
      final radius = rig.glowReach * picture.width;
      final c = ui.Color(glow);
      canvas.drawRect(
          picture,
          ui.Paint()
            ..blendMode = ui.BlendMode.screen
            ..shader = ui.Gradient.radial(at, math.max(1, radius), [
              c.withValues(alpha: rig.glowStrength.clamp(0.0, 1.0)),
              c.withValues(alpha: 0),
            ]));
    }
  }
}
