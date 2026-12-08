// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

/// Width / height of a placeholder figure.
const double placeholderAspectRatio = 0.6;

/// Stand-in for a figure whose sprite is missing or can't be decoded: a paper cut-out silhouette
/// (head and body with a white paper rim), colored deterministically from the figure id, with an
/// optional label (the role name). Drawn at runtime, no asset files. It looks to the right, like
/// a sprite, so mirroring shows the facing; the label stays readable when mirrored.
class PlaceholderSprite extends PositionComponent {
  PlaceholderSprite({
    required this.figure,
    this.label,
    required super.size,
    super.position,
    super.anchor,
  }) : color = placeholderColor(figure);

  final FigureRef figure;
  final String? label;

  /// Fill color, derived from [figure].
  final Color color;

  TextPainter? _labelPainter;

  @override
  void render(Canvas canvas) {
    final w = size.x;
    final h = size.y;
    final head = Offset(w * 0.5, h * 0.19);
    final headRadius = w * 0.28;
    final body = RRect.fromLTRBR(
        w * 0.08, h * 0.33, w * 0.92, h, Radius.circular(w * 0.22));
    final silhouette = Path()
      ..addOval(Rect.fromCircle(center: head, radius: headRadius))
      ..addRRect(body);

    canvas.drawPath(silhouette.shift(Offset(w * 0.03, h * 0.015)),
        Paint()..color = const Color(0x33000000));
    canvas.drawPath(
        silhouette,
        Paint()
          ..color = const Color(0xFFFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.06
          ..strokeJoin = StrokeJoin.round);
    canvas.drawPath(silhouette, Paint()..color = color);

    // Eyes on the right half of the head: the figure looks to the right.
    final eye = Paint()..color = const Color(0xFF212121);
    canvas.drawCircle(head + Offset(headRadius * 0.15, -headRadius * 0.1),
        headRadius * 0.12, eye);
    canvas.drawCircle(head + Offset(headRadius * 0.55, -headRadius * 0.1),
        headRadius * 0.12, eye);

    final text = label;
    if (text == null || text.isEmpty) return;
    final painter = _labelPainter ??= _layoutLabel(text, w);
    canvas.save();
    if (absoluteScale.x < 0) {
      // Keep the label readable on a mirrored figure.
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }
    painter.paint(
        canvas,
        Offset((w - painter.width) / 2,
            body.top + (body.height - painter.height) / 2));
    canvas.restore();
  }

  /// Lays out [text] for a figure [width] wide: one line if it fits at a font down to 60 % of the
  /// base size, else up to two lines (words aren't broken unless a single word is too long).
  static TextPainter _layoutLabel(String text, double width) {
    final maxWidth = width * 0.8;
    final baseSize = width * 0.17;
    TextPainter painter(double fontSize) => TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: fontSize,
              fontWeight: FontWeight.bold,
              shadows: const [Shadow(blurRadius: 3, color: Color(0xAA000000))],
            ),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          maxLines: 2,
          ellipsis: '…',
        );
    final probe = painter(baseSize)..layout();
    final oneLine = probe.width <= maxWidth
        ? baseSize
        : (baseSize * maxWidth / probe.width).clamp(baseSize * 0.6, baseSize);
    probe.dispose();
    return painter(oneLine)..layout(maxWidth: maxWidth);
  }

  @override
  void onRemove() {
    _labelPainter?.dispose();
    _labelPainter = null;
    super.onRemove();
  }
}

/// The placeholder color of [figure]: a hue from a stable hash of its id (FNV-1a), so a figure
/// looks the same in every show and on every run.
Color placeholderColor(FigureRef figure) {
  var hash = 0x811c9dc5;
  for (final unit in figure.id.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  final hue = (hash % 360).toDouble();
  return HSLColor.fromAHSL(1, hue, 0.55, 0.55).toColor();
}
