// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../effects/effects.dart';
import '../domain/stage_port.dart';
import '../domain/stage_style.dart';

/// The caption of the line being spoken, over the stage box. Nothing is shown while there is no
/// caption.
///
/// *Band* (and always for the narrator, an off-stage speaker, or while the speaker's head is
/// unknown): a band at the bottom of the stage box: paper color, about 5 % of the stage height as
/// font size, at most three lines. A role's line starts with its name in bold; the narrator's line
/// is italic, without a name.
///
/// *Bubble*: a paper speech bubble above the speaker's head (same font rules, at most three
/// lines, at most 45 % of the stage wide; a line that doesn't fit uses the band), its tail
/// pointing at the head point; kept inside the stage box (clamped sideways; below the head when there is no room above). It follows the
/// figure. No name: the tail says who speaks.
class CaptionOverlay extends StatelessWidget {
  const CaptionOverlay({
    super.key,
    required this.caption,
    required this.stageHeight,
    this.style = CaptionStyle.band,
    this.speakerHead,
  });

  final ValueListenable<Caption?> caption;

  /// Height of the stage box (logical pixels); the font scales with it.
  final double stageHeight;

  final CaptionStyle style;

  /// The speaker's head point in stage units (see `TheaterGame.speakerHead`); needed for the
  /// bubble.
  final ValueListenable<Offset?>? speakerHead;

  static const paper = Color(0xFFFFF8E7);
  static const ink = Color(0xFF2B2118);

  @override
  Widget build(BuildContext context) {
    final fontSize = stageHeight * StageGeometry.captionFontFraction;
    return ValueListenableBuilder<Caption?>(
      valueListenable: caption,
      builder: (context, current, _) {
        if (current == null) return const SizedBox.shrink();
        final head = speakerHead;
        if (style == CaptionStyle.bubble &&
            current.role != null &&
            head != null) {
          return ValueListenableBuilder<Offset?>(
            valueListenable: head,
            builder: (context, point, _) =>
                point == null || !_fitsBubble(context, current.text, fontSize)
                    ? _band(context, current, fontSize)
                    : _bubble(context, current, fontSize,
                        point * (stageHeight / StageGeometry.height)),
          );
        }
        return _band(context, current, fontSize);
      },
    );
  }

  double get _bubbleWidth => stageHeight * StageGeometry.aspectRatio * 0.45;

  /// Whether [text] fits into the bubble's three lines; a longer line uses the band, so no text
  /// is cut off.
  bool _fitsBubble(BuildContext context, String text, double fontSize) {
    final painter = TextPainter(
      text: TextSpan(
          text: text, style: TextStyle(fontSize: fontSize, height: 1.25)),
      maxLines: 3,
      textAlign: TextAlign.center,
      textDirection: Directionality.of(context),
      textScaler: _textScaler(context),
    )..layout(maxWidth: math.max(0, _bubbleWidth - fontSize * 1.4));
    final fits = !painter.didExceedMaxLines;
    painter.dispose();
    return fits;
  }

  TextScaler _textScaler(BuildContext context) =>
      // The caption scales with the stage; a large system text size still counts, capped so three
      // lines stay on the stage.
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);

  Widget _bubble(
      BuildContext context, Caption current, double fontSize, Offset head) {
    return SpeechBubble(
      key: const ValueKey('speechBubble'),
      head: head,
      maxWidth: _bubbleWidth,
      fontSize: fontSize,
      child: Padding(
        padding: EdgeInsets.symmetric(
            horizontal: fontSize * 0.7, vertical: fontSize * 0.35),
        child: Text(
          current.text,
          key: const ValueKey('caption'),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          textScaler: _textScaler(context),
          style: TextStyle(fontSize: fontSize, height: 1.25, color: ink),
        ),
      ),
    );
  }

  Widget _band(BuildContext context, Caption current, double fontSize) {
    final speaker = current.speakerName;
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        key: const ValueKey('caption'),
        width: double.infinity,
        margin: EdgeInsets.all(fontSize * 0.4),
        padding: EdgeInsets.symmetric(
            horizontal: fontSize * 0.8, vertical: fontSize * 0.4),
        decoration: BoxDecoration(
          color: paper.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(fontSize * 0.5),
          boxShadow: const [
            BoxShadow(blurRadius: 6, color: Color(0x40000000)),
          ],
        ),
        child: Text.rich(
          TextSpan(
            children: [
              if (speaker != null)
                TextSpan(
                  text: '$speaker: ',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              TextSpan(
                text: current.text,
                style: speaker == null
                    ? const TextStyle(fontStyle: FontStyle.italic)
                    : null,
              ),
            ],
          ),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          textScaler: _textScaler(context),
          style: TextStyle(fontSize: fontSize, height: 1.25, color: ink),
        ),
      ),
    );
  }
}

/// Lays out its child (the caption text) as a speech bubble inside the stage box, its tail
/// pointing at [head] (logical pixels in the stage box); see [CaptionOverlay].
class SpeechBubble extends SingleChildRenderObjectWidget {
  const SpeechBubble({
    super.key,
    required this.head,
    required this.maxWidth,
    required this.fontSize,
    super.child,
  });

  final Offset head;
  final double maxWidth;

  /// The caption font size; the bubble's margins, corner radius and tail scale with it.
  final double fontSize;

  @override
  RenderSpeechBubble createRenderObject(BuildContext context) =>
      RenderSpeechBubble(head: head, maxWidth: maxWidth, fontSize: fontSize);

  @override
  void updateRenderObject(
          BuildContext context, RenderSpeechBubble renderObject) =>
      renderObject
        ..head = head
        ..maxWidth = maxWidth
        ..fontSize = fontSize;
}

/// The render object of [SpeechBubble]: fills the stage box, places the bubble and paints it with
/// its tail behind the child.
class RenderSpeechBubble extends RenderShiftedBox {
  RenderSpeechBubble({
    required Offset head,
    required double maxWidth,
    required double fontSize,
  })  : _head = head,
        _maxWidth = maxWidth,
        _fontSize = fontSize,
        super(null);

  Offset _head;
  Offset get head => _head;
  set head(Offset value) {
    if (value == _head) return;
    _head = value;
    markNeedsLayout();
  }

  double _maxWidth;
  set maxWidth(double value) {
    if (value == _maxWidth) return;
    _maxWidth = value;
    markNeedsLayout();
  }

  double _fontSize;
  set fontSize(double value) {
    if (value == _fontSize) return;
    _fontSize = value;
    markNeedsLayout();
  }

  /// The bubble's body, in the stage box (after layout).
  Rect bubble = Rect.zero;

  /// Whether the bubble sits above the head (else below it).
  bool above = true;

  /// The tip of the tail: the head point, kept inside the stage box.
  Offset get tailTip =>
      Offset(_head.dx.clamp(0.0, size.width), _head.dy.clamp(0.0, size.height));

  double get _margin => _fontSize * 0.4;
  double get _tail => _fontSize * 1.1;
  double get _radius => _fontSize * 0.6;

  @override
  void performLayout() {
    size = constraints.biggest;
    final child = this.child;
    if (child == null) return;
    final margin = _margin;
    child.layout(
      BoxConstraints(
          maxWidth: math.max(0, math.min(_maxWidth, size.width - 2 * margin)),
          maxHeight: math.max(0, size.height - 2 * margin)),
      parentUsesSize: true,
    );
    final w = child.size.width;
    final h = child.size.height;
    final tip = tailTip;
    final x = (tip.dx - w / 2)
        .clamp(margin, math.max(margin, size.width - margin - w))
        .toDouble();
    above = tip.dy - _tail - h >= margin;
    final y = above
        ? tip.dy - _tail - h
        : (tip.dy + _tail)
            .clamp(margin, math.max(margin, size.height - margin - h))
            .toDouble();
    (child.parentData! as BoxParentData).offset = Offset(x, y);
    bubble = Rect.fromLTWH(x, y, w, h);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final body = bubble.shift(offset);
    final tip = tailTip + offset;
    final half = _fontSize * 0.45;
    final baseX = tip.dx
        .clamp(body.left + _radius + half,
            math.max(body.left + _radius + half, body.right - _radius - half))
        .toDouble();
    final baseY = above ? body.bottom - 1 : body.top + 1;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(body, Radius.circular(_radius)))
      ..addPolygon(
          [Offset(baseX - half, baseY), tip, Offset(baseX + half, baseY)],
          true);
    final canvas = context.canvas;
    canvas.drawShadow(path, const Color(0xFF000000), 3, false);
    canvas.drawPath(
        path, Paint()..color = CaptionOverlay.paper.withValues(alpha: 0.96));
    canvas.drawPath(
        path,
        Paint()
          ..color = CaptionOverlay.ink.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1, _fontSize * 0.06));
    super.paint(context, offset);
  }
}
