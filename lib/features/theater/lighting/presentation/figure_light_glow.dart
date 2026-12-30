// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../effects/effects.dart';
import 'sprite_light.dart' show SpriteArt, SpriteLight;

/// How a figure glows now (plan lights-and-toolkit, Decisions 4 and 7): a light figure's own
/// glow by its kind ([source]: its colour, reach and strength), or a magic glow a glow step or
/// its colour hint gives ([magic]: one colour or several it cycles through); null: none.
typedef FigureGlow = ({GlowLook? source, MagicGlowLook? magic});

/// The glow of a light figure on stage (a cast sun, a magic wand, a role a glow step lights):
/// the figure's silhouette widened, tinted and blurred behind its art, so it follows the drawn
/// shape (the mask glow of the lighting spike, Decision 3: a cut-out's alpha is its filled
/// silhouette), plus a soft oval halo for a magic glow. It sits in the figure's turn layer under
/// the art, the speaker's glow and the mouth layer, so a talking figure keeps it (plan
/// mouths): the layer behind the art of a figure's [SpriteLight]. The strength eases in and
/// out over [fadeSeconds]; a magic glow's colours cycle and it breathes slowly, nothing moves under
/// [reduceMotion].
class FigureLightGlow extends PositionComponent {
  FigureLightGlow(this._art)
      : super(size: _art.size.clone(), anchor: Anchor.center, priority: -2);

  final SpriteArt _art;

  /// Seconds the glow takes to come and go.
  static const double fadeSeconds = 0.8;

  FigureGlow? _glow;
  double _level = 0;
  double _clock = 0;
  bool reduceMotion = false;

  /// A factor on a magic glow's strength now (plan weather-renderers: a drawn rainbow's glow
  /// rises while a story asks for a rainbow); 1 as looked.
  double boost = 1;

  /// The glow wanted now; null fades it out.
  FigureGlow? get glow => _glow;
  set glow(FigureGlow? value) {
    if (value != null) _glow = value;
    _wanted = value != null;
  }

  bool _wanted = false;

  /// How far the glow has come in (0..1).
  double get level => _level;

  /// The strength drawn now (0..1): the glow's own times its fade.
  double get shownStrength {
    final g = _glow;
    if (g == null) return 0;
    final own = math.max(g.source?.strength ?? 0, g.magic?.strength ?? 0);
    return own * _level;
  }

  /// The magic glow's colour now (its first colour under reduced motion).
  int? get colourNow =>
      _glow?.magic?.colourAt(reduceMotion ? 0 : _clock) ??
      _glow?.source?.colour;

  @override
  void update(double dt) {
    _clock += dt;
    final step = dt / fadeSeconds;
    _level = _wanted ? math.min(1, _level + step) : math.max(0, _level - step);
    if (_level <= 0 && !_wanted) _glow = null;
  }

  @override
  void render(Canvas canvas) {
    final g = _glow;
    if (g == null || _level <= 0) return;
    final half = math.max(size.x, size.y) / 2;
    if (g.magic case final magic?) {
      final look = magic.clamped();
      final breathe = look.pulseHz <= 0 || reduceMotion
          ? 1.0
          : 0.82 + 0.18 * math.sin(_clock * 2 * math.pi * look.pulseHz);
      final s = look.strength * _level * breathe * boost;
      final colour = Color(look.colourAt(reduceMotion ? 0 : _clock));
      _halo(canvas, colour, s, look.reach);
      _silhouette(canvas, colour, half * look.reach * 0.35, s * 0.9);
    }
    if (g.source case final source?) {
      final s = source.strength * _level;
      final colour = Color(source.colour);
      final reach = half * source.reach * 0.45;
      _silhouette(canvas, colour, reach, s * 0.9);
      _silhouette(canvas, colour, reach * 0.4, s);
    }
  }

  /// A soft oval behind the figure, as wide as it plus [reach] of its size.
  void _halo(Canvas canvas, Color colour, double s, double reach) {
    final c = Offset(size.x / 2, size.y / 2);
    final r0 = math.max(size.x, size.y) / 2;
    final r = r0 * (1 + reach);
    final squeeze = (size.x / 2 + r - r0) / r;
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(squeeze, 1)
      ..drawCircle(
          Offset.zero,
          r,
          Paint()
            ..shader = Gradient.radial(Offset.zero, r, [
              colour.withValues(alpha: (0.5 * s).clamp(0.0, 1.0)),
              colour.withValues(alpha: (0.25 * s).clamp(0.0, 1.0)),
              colour.withValues(alpha: 0),
            ], const [
              0,
              0.55,
              1
            ]))
      ..restore();
  }

  /// The art's silhouette widened by [radius] on every side, tinted [colour] at [alpha] and
  /// blurred.
  void _silhouette(Canvas canvas, Color colour, double radius, double alpha) {
    if (alpha <= 0.005 || radius <= 0) return;
    final sigma = radius * 0.57735 + 0.5;
    final bounds = (Offset.zero & size.toSize()).inflate(radius * 4);
    canvas.saveLayer(
      bounds,
      Paint()
        ..imageFilter = ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
        ..colorFilter = ColorFilter.mode(
            colour.withValues(alpha: alpha.clamp(0.0, 1.0)), BlendMode.srcIn),
    );
    canvas
      ..save()
      ..translate(size.x / 2, size.y / 2)
      ..scale(1 + 2 * radius / size.x, 1 + 2 * radius / size.y)
      ..translate(-size.x / 2, -size.y / 2);
    _art.paint(canvas);
    canvas
      ..restore()
      ..restore();
  }
}
