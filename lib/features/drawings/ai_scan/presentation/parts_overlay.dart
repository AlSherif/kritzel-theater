// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../library/library.dart';

/// The colour of part [index] (its box, its attach point and the dot on its chip).
Color partColour(int index) => _partColours[index % _partColours.length];

/// The colour of the mouth's box and the dot on its chip (plan mouths).
const mouthColour = Color(0xFF263238);

/// The `highlighted` value of [PartsOverlay] and [PartsPainter] for the mouth.
const mouthHighlighted = -1;

const _partColours = [
  Color(0xFFD81B60),
  Color(0xFF1E88E5),
  Color(0xFF43A047),
  Color(0xFFFB8C00),
  Color(0xFF8E24AA),
  Color(0xFF00897B),
  Color(0xFF6D4C41),
  Color(0xFF3949AB),
];

/// A figure's sprite with its [parts] drawn over it (plan figure-parts, Decision 7): each
/// part's box, its attach point and a line from the attach point to the part it is attached to
/// (none for the body), in the part's colour, and the [mouth]'s box (plan mouths) with rounded
/// corners in [mouthColour]. The [highlighted] part ([mouthHighlighted]: the mouth) is drawn
/// strong, the others faint. Boxes and points are in 0..1 of the sprite, so the sprite is shown
/// at its own aspect ratio, as large as fits.
class PartsOverlay extends StatelessWidget {
  const PartsOverlay(
      {super.key,
      required this.figure,
      required this.parts,
      this.mouth,
      this.highlighted});

  final Figure figure;
  final List<PartFinding> parts;
  final NormRect? mouth;
  final int? highlighted;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AspectRatio(
        key: const ValueKey('partsOverlay'),
        aspectRatio: figure.box.width / figure.box.height,
        child: Stack(fit: StackFit.expand, children: [
          FigureSprite(figure: figure.id, fit: BoxFit.fill),
          ExcludeSemantics(
            child: CustomPaint(
                painter: PartsPainter(
                    parts: parts, mouth: mouth, highlighted: highlighted)),
          ),
        ]),
      ),
    );
  }
}

/// Paints [parts] and the [mouth] over a sprite that fills the canvas.
class PartsPainter extends CustomPainter {
  PartsPainter({required this.parts, this.mouth, this.highlighted});

  final List<PartFinding> parts;
  final NormRect? mouth;
  final int? highlighted;

  Rect _rect(NormRect box, Size size) => Rect.fromLTRB(box.x0 * size.width,
      box.y0 * size.height, box.x1 * size.width, box.y1 * size.height);

  @override
  void paint(Canvas canvas, Size size) {
    // The highlighted part last, so it lies on top.
    final order = [
      for (var i = 0; i < parts.length; i++)
        if (i != highlighted) i,
      if (highlighted case final h? when h >= 0 && h < parts.length) h,
    ];
    for (final i in order) {
      final part = parts[i];
      final strong = highlighted == null || highlighted == i;
      final colour = partColour(i).withValues(alpha: strong ? 1 : 0.35);
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlighted == i ? 4 : 2.5
        ..color = colour;
      // A light line under each coloured one, so it shows on any drawing (plan design-scan,
      // Decision 2). A figure has up to eight parts to tell apart, more than the look's two
      // overlay colours, so the parts keep their own colours.
      final under = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke.strokeWidth + 2.4
        ..color = Colors.white.withValues(alpha: strong ? 0.9 : 0.3);
      if (part.box case final box?) {
        canvas
          ..drawRect(_rect(box, size), under)
          ..drawRect(_rect(box, size), stroke);
      }
      if (part.attach case final attach?) {
        final point = Offset(attach.x * size.width, attach.y * size.height);
        final parent = part.attachedTo;
        if (parent != null && parent >= 0 && parent < parts.length) {
          if (parts[parent].box case final parentBox?) {
            canvas
              ..drawLine(point, _rect(parentBox, size).center, under)
              ..drawLine(point, _rect(parentBox, size).center, stroke);
          }
        }
        canvas.drawCircle(
            point, highlighted == i ? 8 : 6, Paint()..color = colour);
        canvas.drawCircle(
            point,
            highlighted == i ? 8 : 6,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..color = Colors.white.withValues(alpha: strong ? 1 : 0.5));
      }
    }
    if (mouth case final box?) {
      final strong = highlighted == null || highlighted == mouthHighlighted;
      final rect =
          RRect.fromRectAndRadius(_rect(box, size), const Radius.circular(6));
      // A white rim under the box, so it shows on dark ink too.
      canvas
        ..drawRRect(
            rect,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = highlighted == mouthHighlighted ? 7 : 5
              ..color = Colors.white.withValues(alpha: strong ? 0.9 : 0.4))
        ..drawRRect(
            rect,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = highlighted == mouthHighlighted ? 4 : 2.5
              ..color = mouthColour.withValues(alpha: strong ? 1 : 0.35));
    }
  }

  @override
  bool shouldRepaint(PartsPainter old) =>
      !identical(old.parts, parts) ||
      old.mouth != mouth ||
      old.highlighted != highlighted;
}
