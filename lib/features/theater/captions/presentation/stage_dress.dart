// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/caption_rules.dart';
import '../domain/caption_style.dart';

/// The marks the frame around the stage shows.
enum StageMark { close, replay, turnDevice, pause, play }

/// A caption's colours in a tone: its plate, the text on it and its outline.
typedef CaptionInks = ({Color plate, Color text, Color line});

/// How the frame around the stage and the captions are drawn (ADR-0043; plan
/// design-settings-theater, Decision 11): the stage's dress port. The stage decides size,
/// pages, tone, place and the tail's tip and passes plain values; who draws them is the
/// composition root's: the app with the family's look (`lib/app/stage_dress.dart`, the module
/// `themes`), which the stage itself never imports (ADR-0040: its compile closure holds no
/// other module's widgets). Unwired, the stage wears [PlainStageDress].
abstract interface class StageDress {
  /// The families of the caption fonts a family may choose instead of the dress's own (the
  /// app: the bundled reading fonts); a stored choice outside them reads as "As the look".
  List<String> captionFonts(BuildContext context);

  /// The colours of a caption in [tone].
  CaptionInks captionInks(BuildContext context, CaptionLight tone);

  /// How opaque the plate's or the bubble's fill is for [background] in [tone] (0: none).
  double captionFill(
      BuildContext context, CaptionLight tone, CaptionBackground background);

  /// The caption's text style at [fontSize] (the stage's unit: 5 % of its height; a font may
  /// scale it so its small letters are as high as another's), in [fontFamily] (null: the
  /// dress's own font). [outlined] ("Text only"): the letters carry an opaque outline in the
  /// plate's colour instead of a halo.
  TextStyle captionText(BuildContext context,
      {required CaptionLight tone,
      required double fontSize,
      String? fontFamily,
      bool outlined = false});

  /// The subtitle's plate around [child], its fill [fill] opaque.
  Widget subtitlePlate(BuildContext context,
      {required CaptionLight tone,
      required double fill,
      required EdgeInsets padding,
      required Widget child});

  /// The speech bubble around [child], its fill [fill] opaque under an opaque outline, its
  /// tail ending at [tailTip] (in the bubble's own coordinates; null: no tail).
  Widget speechBubble(BuildContext context,
      {required CaptionLight tone,
      required double fill,
      Offset? tailTip,
      required EdgeInsets padding,
      required Widget child});

  /// A control on the frame, shown as its mark alone; [label] is what a screen reader says.
  Widget frameMark(BuildContext context,
      {required StageMark mark,
      required String label,
      required VoidCallback onPressed});

  /// A labelled way on at the end of a show; [primary] for "Play again". [icon] is a plain
  /// glyph for it, [mark] what the dress may know it by (the app: the look's icon id).
  Widget endAction(BuildContext context,
      {required String label,
      required IconData icon,
      Object? mark,
      required bool primary,
      required VoidCallback onPressed});

  /// A short note on the frame ("Turn the device").
  Widget frameNote(BuildContext context,
      {required StageMark mark, required String text});
}

/// The [StageDress] of this composition root; unwired the plain one (a stage without a look
/// still plays: the web stage, the developer player, tests).
final stageDressProvider =
    Provider<StageDress>((ref) => const PlainStageDress());

/// The stage's own plain dress: paper-coloured plates and bubbles with ink text in the
/// device's font, Material glyphs and buttons on the frame. No look, no drawn medium.
final class PlainStageDress implements StageDress {
  const PlainStageDress();

  static const paper = Color(0xFFFFF8E7);
  static const ink = Color(0xFF2B2118);

  @override
  List<String> captionFonts(BuildContext context) => const [];

  @override
  CaptionInks captionInks(BuildContext context, CaptionLight tone) =>
      tone == CaptionLight.day
          ? (plate: paper, text: ink, line: ink)
          : (plate: ink, text: paper, line: paper);

  @override
  double captionFill(BuildContext context, CaptionLight tone,
          CaptionBackground background) =>
      switch (background) {
        CaptionBackground.soft => tone == CaptionLight.day ? 0.60 : 0.70,
        CaptionBackground.solid => 0.94,
        CaptionBackground.textOnly => 0,
      };

  @override
  TextStyle captionText(BuildContext context,
      {required CaptionLight tone,
      required double fontSize,
      String? fontFamily,
      bool outlined = false}) {
    final inks = captionInks(context, tone);
    final r = fontSize * 0.10;
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      height: 1.25,
      color: inks.text,
      decoration: TextDecoration.none,
      shadows: outlined
          ? [
              Shadow(
                  color: inks.plate.withValues(alpha: 0.9),
                  blurRadius: fontSize * 0.14),
              for (var i = 0; i < 16; i++)
                Shadow(
                    color: inks.plate,
                    offset: Offset(math.cos(i * math.pi / 8) * r,
                        math.sin(i * math.pi / 8) * r)),
            ]
          : [
              Shadow(color: inks.plate, blurRadius: fontSize * 0.14),
              Shadow(color: inks.plate, blurRadius: fontSize * 0.07),
            ],
    );
  }

  @override
  Widget subtitlePlate(BuildContext context,
          {required CaptionLight tone,
          required double fill,
          required EdgeInsets padding,
          required Widget child}) =>
      DecoratedBox(
        decoration: BoxDecoration(
          color: captionInks(context, tone).plate.withValues(alpha: fill),
          borderRadius: BorderRadius.circular(padding.left * 0.6),
        ),
        child: Padding(padding: padding, child: child),
      );

  @override
  Widget speechBubble(BuildContext context,
      {required CaptionLight tone,
      required double fill,
      Offset? tailTip,
      required EdgeInsets padding,
      required Widget child}) {
    final inks = captionInks(context, tone);
    return CustomPaint(
      painter: _PlainBubble(
          fill: inks.plate.withValues(alpha: fill),
          line: inks.line.withValues(alpha: 0.6),
          radius: padding.left * 0.85,
          tailTip: tailTip),
      child: Padding(padding: padding, child: child),
    );
  }

  @override
  Widget frameMark(BuildContext context,
          {required StageMark mark,
          required String label,
          required VoidCallback onPressed}) =>
      IconButton.filled(
        onPressed: onPressed,
        tooltip: label,
        iconSize: 32,
        constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xCC000000),
          foregroundColor: Colors.white,
        ),
        icon: Icon(_glyph(mark)),
      );

  @override
  Widget endAction(BuildContext context,
      {required String label,
      required IconData icon,
      Object? mark,
      required bool primary,
      required VoidCallback onPressed}) {
    final style = FilledButton.styleFrom(
      minimumSize: primary ? const Size(220, 72) : const Size(160, 64),
      textStyle: TextStyle(fontSize: primary ? 26 : 22),
    );
    final glyph = Icon(icon, size: primary ? 40 : 32);
    return primary
        ? FilledButton.icon(
            onPressed: onPressed, icon: glyph, label: Text(label), style: style)
        : FilledButton.tonalIcon(
            onPressed: onPressed,
            icon: glyph,
            label: Text(label),
            style: style);
  }

  @override
  Widget frameNote(BuildContext context,
          {required StageMark mark, required String text}) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_glyph(mark), color: Colors.white70, size: 32),
          const SizedBox(width: 12),
          Flexible(
            child: Text(text,
                style: const TextStyle(color: Colors.white70, fontSize: 18)),
          ),
        ],
      );

  static IconData _glyph(StageMark mark) => switch (mark) {
        StageMark.close => Icons.close,
        StageMark.replay => Icons.replay,
        StageMark.turnDevice => Icons.screen_rotation,
        StageMark.pause => Icons.pause,
        StageMark.play => Icons.play_arrow,
      };
}

/// The plain bubble: a rounded box and a straight tail to the tip, filled, with a line
/// around both.
class _PlainBubble extends CustomPainter {
  _PlainBubble(
      {required this.fill,
      required this.line,
      required this.radius,
      required this.tailTip});

  final Color fill, line;
  final double radius;
  final Offset? tailTip;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    var shape = Path()
      ..addRRect(RRect.fromRectAndRadius(box, Radius.circular(radius)));
    final tip = tailTip;
    if (tip != null && !box.inflate(2).contains(tip)) {
      // the tail leaves the box on the way from its middle to the tip
      final c = box.center, d = tip - c;
      final tx = d.dx == 0 ? double.infinity : (size.width / 2) / d.dx.abs();
      final ty = d.dy == 0 ? double.infinity : (size.height / 2) / d.dy.abs();
      final base = c + d * math.min(tx, ty) * 0.92;
      final across = tx < ty ? const Offset(0, 1) : const Offset(1, 0);
      final half = math.min(size.shortestSide * 0.22, radius);
      final tail = Path()
        ..moveTo((base - across * half).dx, (base - across * half).dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo((base + across * half).dx, (base + across * half).dy)
        ..close();
      shape = Path.combine(PathOperation.union, shape, tail);
    }
    if (fill.a > 0) canvas.drawPath(shape, Paint()..color = fill);
    canvas.drawPath(
        shape,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1, radius * 0.1));
  }

  @override
  bool shouldRepaint(_PlainBubble old) =>
      old.fill != fill ||
      old.line != line ||
      old.radius != radius ||
      old.tailTip != tailTip;
}
