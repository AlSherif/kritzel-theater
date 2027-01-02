// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../../effects/effects.dart';
import '../../particles/particles.dart';
import '../domain/light_bow.dart';
import 'bow_ramps.dart';

/// A rainbow of light (plan weather-renderers, T5, revision 4): the bow's soft colour ramp
/// (`bowRamp`, built once in the [ramps]) drawn along its arc as a triangle mesh
/// (`Canvas.drawVertices` with the ramp as an image shader), opposite the rig's key
/// (`bowOf`). Four rings at 0.60, 0.90, 1.00 and 1.42 R with 48 segments at the full level, two
/// rings with 24 (lean) or 16 (minimal) segments.
///
/// The first strip multiplies the picture (light multiplies the drawing, ADR-0036: on white
/// paper a bow shows as colour taken out of the light), the second screens it at the look's
/// glow strip (what shows on a dark picture); the full level draws both, lean and minimal the
/// one the ambient's brightness asks for. The shimmer, the leaning across the bow, the bloom
/// while it appears and the legs' fade are vertex colours (no extra draw, no shader of its own,
/// no layer, no blur a frame). While it appears a few glints travel along the arc (the atlas's
/// glint and soft disc, one atlas draw per blend); they count against the particle [budget].
///
/// At night (no key shining) the bow plays at 1.5 times its strength under the night's light;
/// under a moon its colours are paler (the moon's ramp). It fades out over 2.5 s after [stop]
/// (or after [seconds]) and removes itself. Under [reduceMotion]: the plain fade, no shimmer,
/// no glints.
class LightBow extends PositionComponent {
  LightBow({
    required BowLook look,
    required this.atlas,
    required this.ramps,
    required LightRig Function() rig,
    required ui.Rect Function() picture,
    this.detail = DetailBudget.full,
    this.reduceMotion = false,
    this.seconds,
    ParticleBudget? budget,
    super.priority,
  })  : look = look.clamped(),
        _rig = rig,
        _picture = picture,
        budget = budget ?? ParticleBudget(),
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  final BowLook look;
  final WeatherAtlas atlas;
  final BowRamps ramps;
  final LightRig Function() _rig;
  final ui.Rect Function() _picture;
  final DetailBudget detail;
  final bool reduceMotion;

  /// How long it stands before it fades out by itself (null: until [stop]).
  final double? seconds;
  final ParticleBudget budget;

  double _t = 0;
  double _out = 0;
  bool _stopping = false;
  int _lent = 0;
  int _glintsNow = 0;

  /// The vertices' rings (shares of R) at this level.
  late final List<double> _rings = detail.level == StageDetail.full
      ? const [0.60, 0.90, 1.00, 1.42]
      : const [BowRamp.inner, BowRamp.outer];
  late final int _segments = switch (detail.level) {
    StageDetail.full => 48,
    StageDetail.lean => 24,
    StageDetail.minimal => 16,
  };
  late final int _columns = _segments + 1;
  late final Float32List _positions = Float32List(_rings.length * _columns * 2);
  late final Float32List _texture = Float32List(_rings.length * _columns * 2);
  late final Int32List _colours = Int32List(_rings.length * _columns);
  late final Uint16List _indices = _indicesOf(_rings.length, _segments);

  /// Seconds since it began to appear.
  double get age => _t;

  /// Whether it is fading out.
  bool get stopping => _stopping;

  /// How many bows it draws at this level (1, or 2 with the second).
  int get bows => look.secondAt(detail.level) ? 2 : 1;

  /// The triangles a strip draws (for tests).
  int get triangles => _indices.length ~/ 3;

  /// The strips it draws now: multiply, screen or both (for tests and the probe).
  List<ui.BlendMode> get strips => detail.level == StageDetail.full
      ? const [ui.BlendMode.multiply, ui.BlendMode.screen]
      : [_bright ? ui.BlendMode.multiply : ui.BlendMode.screen];

  /// The glints drawn in the last frame.
  int get glints => _glintsNow;

  /// The bow's strength now: the look's, × the appearing (bloom included), the fade out and the
  /// night's 1.5.
  double get strength => look.strength * _factor;

  double get _night {
    final rig = _rig();
    // No key of the time's shining (a night, also with a drawn moon's gentle light; a room), but
    // not the picture as drawn.
    final dark =
        rig.keyIsDrawnMoon || (rig.key.shining < 0.05 && !rig.key.moon);
    return !rig.isAsDrawn && dark ? 1.5 : 1;
  }

  double get _factor {
    final appear = bowAppear(_t, bloom: look.bloom, reduceMotion: reduceMotion);
    final out = _stopping
        ? (1 - _out / bowFadeOutSeconds).clamp(0.0, 1.0).toDouble()
        : 1.0;
    return appear * out * _night;
  }

  /// Whether the ambient is bright (the lean and minimal levels then draw the multiply strip).
  bool get _bright {
    final sky = _rig().sky;
    final r = ((sky >> 16) & 0xFF) / 255,
        g = ((sky >> 8) & 0xFF) / 255,
        b = (sky & 0xFF) / 255;
    return 0.2126 * r + 0.7152 * g + 0.0722 * b >= 0.5;
  }

  /// Fades it out over 2.5 s, then it removes itself.
  void stop() => _stopping = true;

  @override
  Future<void> onLoad() async {
    final want = look.glintsAt(detail.level) +
        (look.glintEvery > 0 && detail.level == StageDetail.full ? 2 : 0);
    if (!reduceMotion) {
      while (_lent < want && budget.take()) {
        _lent++;
      }
    }
  }

  @override
  void onRemove() {
    budget.give(_lent);
    _lent = 0;
    super.onRemove();
  }

  @override
  void update(double dt) {
    _t += dt;
    if (seconds case final s? when _t >= s) _stopping = true;
    if (_stopping) {
      _out += dt;
      if (_out >= bowFadeOutSeconds) removeFromParent();
    }
    // The appearing's glints are done after 2.25 s: their share of the budget goes back (a
    // glowing bow keeps two for its glint now and then).
    if (_t > 2.3 && look.glintEvery <= 0 && _lent > 0) {
      budget.give(_lent);
      _lent = 0;
    }
  }

  static Uint16List _indicesOf(int rings, int segments) {
    final out = <int>[];
    final columns = segments + 1;
    for (var r = 0; r < rings - 1; r++) {
      for (var i = 0; i < segments; i++) {
        final a = r * columns + i, b = a + 1;
        final c = a + columns, d = c + 1;
        out.addAll([a, b, c, b, d, c]);
      }
    }
    return Uint16List.fromList(out);
  }

  @override
  void render(ui.Canvas canvas) {
    final factor = _factor;
    if (factor <= 0.001) return;
    final rig = _rig();
    final picture = _picture();
    final rect = (
      left: picture.left,
      top: picture.top,
      width: picture.width,
      height: picture.height
    );
    final place = bowOf(rig.key.arc, rect);
    final ramp = ramps.ramp(look, detail.level,
        moon: rig.key.moon && !rig.keyIsDrawnMoon, second: bows == 2);
    final still = reduceMotion;
    // The legs: from where the outer ring leaves the fade to the other side.
    final low = ((place.cy - place.fadeTo) / (place.radius * BowRamp.outer))
        .clamp(-1.0, 1.0);
    final phi0 = math.max(0.0, math.asin(low));
    final span = math.pi - 2 * phi0;
    for (var c = 0; c < _columns; c++) {
      final s = c / _segments;
      final phi = phi0 + span * s;
      final cos = math.cos(phi), sin = math.sin(phi);
      for (var r = 0; r < _rings.length; r++) {
        final share = _rings[r];
        final rr = place.radius * share;
        final x = place.cx + rr * cos, y = place.cy - rr * sin;
        final v = r * _columns + c;
        _positions
          ..[v * 2] = x
          ..[v * 2 + 1] = y;
        _texture
          ..[v * 2] = BowRamp.texelOf(share)
          ..[v * 2 + 1] = 1;
      }
    }
    final strips = this.strips;
    canvas
      ..save()
      ..clipRect(picture);
    for (final mode in strips) {
      final stripAlpha = mode == ui.BlendMode.screen ? look.glowStrip : 1.0;
      for (var c = 0; c < _columns; c++) {
        final s = c / _segments;
        final shimmer = bowShimmer(s, _t,
                level: detail.level, depth: look.shimmer, reduceMotion: still) /
            (detail.level == StageDetail.full && !still ? 0.82 : 1);
        final lean = detail.level == StageDetail.full
            ? bowLean(s, _t, reduceMotion: still)
            : 0.0;
        for (var r = 0; r < _rings.length; r++) {
          final v = r * _columns + c;
          final y = _positions[v * 2 + 1];
          final legs = 1 - _smooth(place.fadeFrom, place.fadeTo, y);
          final share = _rings[r];
          final across = share == 0.90
              ? 1 + lean
              : share == 1.00
                  ? 1 - lean
                  : 1.0;
          final a = (factor *
                  shimmer *
                  across *
                  legs *
                  stripAlpha /
                  BowRamps.rampHeadroom)
              .clamp(0.0, 1.0);
          _colours[v] = (a * 255).round() << 24 | 0x00FFFFFF;
        }
      }
      canvas.drawVertices(
          ui.Vertices.raw(ui.VertexMode.triangles, _positions,
              textureCoordinates: _texture,
              colors: _colours,
              indices: _indices),
          ui.BlendMode.modulate,
          ui.Paint()
            ..shader = ui.ImageShader(
                ramp, ui.TileMode.clamp, ui.TileMode.clamp, _identity)
            ..blendMode = mode
            ..filterQuality = ui.FilterQuality.low);
    }
    canvas.restore();
    _drawGlints(canvas, place, rig, rect, strips);
  }

  static final Float64List _identity =
      Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);

  static double _smooth(double from, double to, double x) {
    final t = ((x - from) / (to - from)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  void _drawGlints(ui.Canvas canvas, BowPlace place, LightRig rig,
      BowRect picture, List<ui.BlendMode> strips) {
    _glintsNow = 0;
    if (reduceMotion || _lent == 0) return;
    final glints = bowGlints(
        _t, look.glintsAt(detail.level), place, rig.key.arc, picture,
        stageHeight: StageGeometry.height,
        every: detail.level == StageDetail.full ? look.glintEvery : 0);
    if (glints.isEmpty) return;
    final shown = glints.take(_lent).toList();
    _glintsNow = shown.length;
    final glint = atlas.rectOf(WeatherSprite.glint);
    final disc = atlas.rectOf(WeatherSprite.softDisc);
    final n = shown.length * 2;
    final transforms = Float32List(n * 4);
    final rects = Float32List(n * 4);
    final colours = Int32List(n);
    final fade = (_stopping
            ? (1 - _out / bowFadeOutSeconds).clamp(0.0, 1.0).toDouble()
            : 1.0) *
        math.min(1.0, look.strength);
    void fill(bool added) {
      var k = 0;
      for (final g in shown) {
        for (final (cell, grow) in [(disc, 0.8), (glint, 1.0)]) {
          final scale = g.size * grow / cell.width;
          final o = k * 4;
          transforms
            ..[o] = scale
            ..[o + 1] = 0
            ..[o + 2] = g.x - scale * cell.width / 2
            ..[o + 3] = g.y - scale * cell.height / 2;
          rects
            ..[o] = cell.left
            ..[o + 1] = cell.top
            ..[o + 2] = cell.right
            ..[o + 3] = cell.bottom;
          final alpha =
              (g.alpha * fade * (added ? 0.55 : 0.85)).clamp(0.0, 1.0);
          final colour = added ? _mix(g.colour, 0xFFFFFFFF, 0.6) : g.colour;
          colours[k] = (alpha * 255).round() << 24 | (colour & 0x00FFFFFF);
          k++;
        }
      }
    }

    final passes = detail.level == StageDetail.full
        ? const [false, true]
        : [strips.single == ui.BlendMode.screen];
    for (final added in passes) {
      fill(added);
      canvas.drawRawAtlas(
          atlas.image,
          transforms,
          rects,
          colours,
          ui.BlendMode.modulate,
          null,
          ui.Paint()
            // Source-over, not multiply: on light paper the two tint alike, and an advanced
            // blend in `drawRawAtlas` drew nothing on the Android emulator's Impeller.
            ..blendMode = added ? ui.BlendMode.plus : ui.BlendMode.srcOver
            ..filterQuality = ui.FilterQuality.low);
    }
  }

  static int _mix(int a, int b, double t) {
    int ch(int shift) {
      final x = (a >> shift) & 0xFF, y = (b >> shift) & 0xFF;
      return (x + (y - x) * t).round().clamp(0, 255);
    }

    return 0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0);
  }
}
