// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../definitions/definitions.dart';
import '../../media/media.dart';
import '../domain/contrast.dart';
import 'kritzel_look.dart';
import 'kritzel_theme_scope.dart';
import 'parts.dart';
import 'specs.dart';

// The caption components the theater draws with (plan theme-components, Decision 12; the
// rules and numbers are plan design-settings-theater's, "Captions and speech bubbles"): the
// subtitle plate, the speech bubble frame and the caption text style, in the preset's medium.
// Plain values only: no stage, no figure, no story. The theater decides size, place, pages
// and tone.

/// The fills the theater's "Caption background" names: "Soft" (60 % for a paper-coloured
/// plate, 70 % for a dark one), "Solid" (94 %) and "Text only" (none).
abstract final class CaptionFill {
  static const solid = 0.94;
  static const none = 0.0;

  /// "Soft" for a plate of [colours].
  static double soft(CaptionColours colours) => colours.darkPlate ? 0.70 : 0.60;
}

/// A caption's colours in a tone (opaque ARGB): the plate, the text on it and the outline.
final class CaptionColours {
  const CaptionColours(
      {required this.plate, required this.text, required this.line});

  /// By day the look's own paper with its ink; in the night tone a light look shows the dark
  /// plate with light text (its ink as the plate, its paper as the text) and its line mixed
  /// 45 % toward its paper; the dark look is the same in both.
  factory CaptionColours.of(KritzelLook look, CaptionTone tone) {
    final p = look.preset;
    final line = look.medium.renderer == MediumRenderer.fingerPaint
        ? p.palette.first
        : look.colours.main;
    if (p.dark || tone == CaptionTone.day) {
      return CaptionColours(plate: p.ground, text: p.ink, line: line);
    }
    return CaptionColours(
        plate: p.ink, text: p.ground, line: mixArgb(line, p.ground, 0.45));
  }

  final int plate, text, line;

  bool get darkPlate => relativeLuminance(plate) < 0.2;

  /// The worst contrast of the text against its plate at [fill] over any picture: the plate
  /// laid over pure black and over pure white.
  double worstContrast(double fill) => math.min(
      contrastRatio(text, layArgb(plate, fill, 0xFF000000)),
      contrastRatio(text, layArgb(plate, fill, 0xFFFFFFFF)));
}

/// The size factor of the caption font [fontFamily] (default: the preset's reading font): what
/// a size is multiplied by so the small letters are equally high in every look. 1 for a font
/// the looks don't know.
double captionSizeFactorOf(BuildContext context, {String? fontFamily}) {
  final look = KritzelThemeScope.of(context);
  return look.readingFontFactors[fontFamily ?? look.preset.readingFont] ?? 1;
}

/// The caption text style (Decision 12): the preset's reading font (or [fontFamily], the
/// family's own choice), the tone's text colour, [fontSize] times the font's size factor, and
/// a halo in the plate's colour; with [outlined] ("Text only") instead an opaque outline of
/// 0.10 of the font size with a soft shadow of the same colour.
TextStyle captionTextStyleOf(
  BuildContext context, {
  required CaptionTone tone,
  required double fontSize,
  String? fontFamily,
  bool outlined = false,
}) {
  final look = KritzelThemeScope.of(context);
  final colours = CaptionColours.of(look, tone);
  final size = fontSize * captionSizeFactorOf(context, fontFamily: fontFamily);
  final plate = Color(colours.plate);
  final r = size * captionOutlineShare;
  return TextStyle(
    fontFamily: fontFamily ?? look.preset.readingFont,
    fontFamilyFallback: look.preset.readingFontFallbacks,
    fontSize: size,
    height: 1.25,
    color: Color(colours.text),
    decoration: TextDecoration.none,
    shadows: outlined
        ? [
            Shadow(color: plate.withValues(alpha: 0.7), blurRadius: size * 0.3),
            for (var i = 0; i < 16; i++)
              Shadow(
                  color: plate,
                  offset: Offset(math.cos(i * math.pi / 8) * r,
                      math.sin(i * math.pi / 8) * r)),
            for (var i = 0; i < 8; i++)
              Shadow(
                  color: plate,
                  offset: Offset(math.cos(i * math.pi / 4) * r * 0.5,
                      math.sin(i * math.pi / 4) * r * 0.5)),
          ]
        : [
            Shadow(color: plate, blurRadius: size * 0.16),
            Shadow(color: plate, blurRadius: size * 0.08),
          ],
  );
}

/// The width of the "Text only" outline as a share of the font size.
const captionOutlineShare = 0.10;

/// The subtitle plate in the preset's shape (design system section 10): a rounded tab (finger
/// paint), a torn paper strip (coloured pencil), a dark panel with a neon line along its top
/// (neon), a plain slip with a fine graphite line (graphite). Its fill has any opacity
/// ([fill] from 0, none, to 1) under an opaque outline; no shadow lies under it. The same
/// [seed] gives the same plate.
class CaptionPlate extends StatelessWidget {
  const CaptionPlate({
    super.key,
    required this.tone,
    required this.fill,
    this.seed = 1,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
    required this.child,
  });

  final CaptionTone tone;
  final double fill;
  final int seed;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final colours = CaptionColours.of(look, tone);
    final opacity = fill.clamp(0.0, 1.0);
    final plate = Color(colours.plate).withValues(alpha: opacity);
    final Widget back = switch (look.medium.renderer) {
      MediumRenderer.fingerPaint => CustomPaint(
          painter: _FillPainter(
              plate,
              (size) => Path()
                ..addRRect(RRect.fromRectAndRadius(Offset.zero & size,
                    Radius.circular(math.min(size.height * 0.42, 26))))),
        ),
      MediumRenderer.colouredPencil => opacity == 0
          ? const SizedBox.shrink()
          : PaperPiece(
              paper: DrawablePaper(
                  colour: plate.toARGB32(),
                  shadow: 0,
                  roughness: 2.6,
                  inset: 2),
              seed: seed),
      MediumRenderer.neon => Stack(children: [
          Positioned.fill(
              child: CustomPaint(
                  painter: _FillPainter(
                      plate,
                      (size) => Path()
                        ..addRRect(RRect.fromRectAndRadius(
                            Offset.zero & size, const Radius.circular(3)))))),
          Positioned(
              top: 0,
              left: 2,
              right: 2,
              child: DrawnLine(
                  colour: colours.line, seed: seed, height: 8, weight: 1.5)),
        ]),
      MediumRenderer.graphite => Stack(children: [
          Positioned.fill(
              child: CustomPaint(
                  painter: _FillPainter(
                      plate,
                      (size) =>
                          Path()..addRect((Offset.zero & size).deflate(2))))),
          Positioned.fill(
              child: _Outline(_slip, colours.line, seed, weight: 0.6)),
        ]),
    };
    return Stack(children: [
      Positioned.fill(child: RepaintBoundary(child: back)),
      Padding(padding: padding, child: child),
    ]);
  }
}

const _slip = 'M2 3 L98 2.5 L98.5 97 L1.5 97.5 Z';
const _blob =
    'M50 3 C80 3 97 16 97 50 C97 84 80 97 50 97 C20 97 3 84 3 50 C3 16 20 3 50 3 Z';
const _bubble =
    'M12 4 L88 3.5 C94 3.5 97 8 97 15 L97.5 85 C97.5 92 94 96 88 96 '
    'L12 96.5 C6 96.5 3 92 3 85 L2.5 15 C2.5 8 6 4 12 4 Z';
const _panel = 'M2 5 L98 3 L97 96 L3 97 Z';

/// The path data [d] (absolute M, L, C, Z in a 100 box) stretched over [size].
Path _stretched(String d, Size size) {
  final path = Path();
  final sx = size.width / 100, sy = size.height / 100;
  final tokens = RegExp(r'[MLCZ]|-?\d+(?:\.\d+)?')
      .allMatches(d)
      .map((m) => m[0]!)
      .toList();
  var i = 0;
  double x() => double.parse(tokens[i++]) * sx;
  double y() => double.parse(tokens[i++]) * sy;
  while (i < tokens.length) {
    switch (tokens[i++]) {
      case 'M':
        path.moveTo(x(), y());
      case 'L':
        path.lineTo(x(), y());
      case 'C':
        path.cubicTo(x(), y(), x(), y(), x(), y());
      case 'Z':
        path.close();
    }
  }
  return path;
}

class _FillPainter extends CustomPainter {
  _FillPainter(this.colour, this.shape);

  final Color colour;
  final Path Function(Size size) shape;

  @override
  void paint(Canvas canvas, Size size) {
    if (colour.a == 0) return;
    canvas.drawPath(shape(size), Paint()..color = colour);
  }

  @override
  bool shouldRepaint(_FillPainter old) => old.colour != colour;
}

/// A closed outline stretched over its place in the look's medium, simply there: painted once
/// per size, colour and seed and kept (the picture cache).
class _Outline extends StatelessWidget {
  const _Outline(this.path, this.colour, this.seed, {this.weight = 1});

  final String path;
  final int colour, seed;
  final double weight;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    return DrawnBox(
      drawable: DrawablePath([PathPart(path, line: 0, weight: weight)],
          boxWidth: 100, boxHeight: 100, stretch: true),
      style: DrawStyle.of(look.preset, look.medium,
          seed: seed, palette: [colour], looseLine: colour),
      drawIn: DrawIn.finished,
    );
  }
}

/// The speech bubble's frame in the preset's shape (design system section 10): a round blob
/// with a finger-paint rim, a paper bubble with a wobbly pencil outline and a bent tail, the
/// dark panel with a neon outline, a paper bubble with a fine graphite line. The fill has any
/// opacity under an opaque outline. The tail runs from the bubble's edge to [tailTip] (in the
/// frame's own coordinates, outside its box; null: no tail). The outline is painted once per
/// size and [seed] and kept: only the tail is painted again while its tip moves.
class SpeechBubbleFrame extends StatelessWidget {
  const SpeechBubbleFrame({
    super.key,
    required this.tone,
    required this.fill,
    this.tailTip,
    this.seed = 1,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    required this.child,
  });

  final CaptionTone tone;
  final double fill;
  final Offset? tailTip;
  final int seed;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final colours = CaptionColours.of(look, tone);
    final renderer = look.medium.renderer;
    final (path, weight, lineWidth) = switch (renderer) {
      MediumRenderer.fingerPaint => (_blob, 2.6, 5.0),
      MediumRenderer.colouredPencil => (_bubble, 1.0, 2.4),
      MediumRenderer.neon => (_panel, 1.5, 2.4),
      MediumRenderer.graphite => (_bubble, 0.6, 1.3),
    };
    final plate = Color(colours.plate).withValues(alpha: fill.clamp(0.0, 1.0));
    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(
        child: CustomPaint(
          painter: _BubblePainter(
            path: path,
            fill: plate,
            line: Color(colours.line),
            lineWidth: lineWidth,
            tailTip: tailTip,
            bent: renderer == MediumRenderer.colouredPencil,
            glow: renderer == MediumRenderer.neon,
          ),
        ),
      ),
      // the outline: its own layer, kept while the tail moves
      Positioned.fill(
          child: RepaintBoundary(
              child: _Outline(path, colours.line, seed, weight: weight))),
      Padding(padding: padding, child: child),
    ]);
  }
}

/// The bubble's fill and its tail (fill and two strokes to the tip).
class _BubblePainter extends CustomPainter {
  _BubblePainter({
    required this.path,
    required this.fill,
    required this.line,
    required this.lineWidth,
    required this.tailTip,
    required this.bent,
    required this.glow,
  });

  final String path;
  final Color fill, line;
  final double lineWidth;
  final Offset? tailTip;
  final bool bent, glow;

  @override
  void paint(Canvas canvas, Size size) {
    final body = _stretched(path, size);
    final tip = tailTip;
    final hasTail =
        tip != null && !(Offset.zero & size).inflate(4).contains(tip);
    Path? tail;
    Offset? a, b, bend;
    if (hasTail) {
      // the tail starts on the box's edge, on the way from the middle to the tip
      final c = size.center(Offset.zero);
      final d = tip - c;
      final tx =
          d.dx == 0 ? double.infinity : (size.width / 2 - 4) / d.dx.abs();
      final ty =
          d.dy == 0 ? double.infinity : (size.height / 2 - 4) / d.dy.abs();
      final t = math.min(tx, ty);
      final base = c + d * t;
      final along = tx < ty ? const Offset(0, 1) : const Offset(1, 0);
      final half = math.min(size.shortestSide * 0.16, 14.0);
      final lo = tx < ty ? 8.0 : 8.0;
      final hi = (tx < ty ? size.height : size.width) - 8;
      double clampAlong(double v) =>
          v.clamp(lo + half, math.max(lo + half, hi - half));
      final mid = tx < ty
          ? Offset(base.dx, clampAlong(base.dy))
          : Offset(clampAlong(base.dx), base.dy);
      a = mid - along * half;
      b = mid + along * half;
      final n = Offset(-(tip - mid).dy, (tip - mid).dx) * (bent ? 0.14 : 0);
      bend = n;
      tail = Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo((a.dx + tip.dx) / 2 + n.dx,
            (a.dy + tip.dy) / 2 + n.dy, tip.dx, tip.dy)
        ..quadraticBezierTo(
            (b.dx + tip.dx) / 2 + n.dx, (b.dy + tip.dy) / 2 + n.dy, b.dx, b.dy)
        ..close();
    }
    if (fill.a > 0) {
      final shape =
          tail == null ? body : Path.combine(PathOperation.union, body, tail);
      canvas.drawPath(shape, Paint()..color = fill);
    }
    if (tail != null) {
      final strokes = Path()
        ..moveTo(a!.dx, a.dy)
        ..quadraticBezierTo((a.dx + tip!.dx) / 2 + bend!.dx,
            (a.dy + tip.dy) / 2 + bend.dy, tip.dx, tip.dy)
        ..quadraticBezierTo((b!.dx + tip.dx) / 2 + bend.dx,
            (b.dy + tip.dy) / 2 + bend.dy, b.dx, b.dy);
      Paint stroke(double width, double alpha) => Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = line.withValues(alpha: alpha);
      if (glow) {
        // the neon glow: three wider strokes under the core, as the medium lays them
        for (final (w, al) in [(5.0, 0.10), (3.2, 0.18), (2.0, 0.34)]) {
          canvas.drawPath(strokes, stroke(lineWidth * w, al));
        }
      }
      canvas.drawPath(strokes, stroke(lineWidth, 1));
    }
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.tailTip != tailTip ||
      old.fill != fill ||
      old.line != line ||
      old.path != path ||
      old.lineWidth != lineWidth;
}
