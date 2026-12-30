// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../library/library.dart' show drawingMatColourOf;
import '../domain/review.dart';
import 'review_controller.dart';

/// The part of the drawing a review figure covers, on the neutral mat, with a line in the
/// colour of the figure's outline on the canvas.
class ReviewFigureThumb extends StatelessWidget {
  const ReviewFigureThumb(
      {super.key,
      required this.controller,
      required this.figure,
      this.size = 64});

  final ReviewController controller;
  final ReviewFigure figure;

  /// Width and height, frame included.
  final double size;

  @override
  Widget build(BuildContext context) {
    final image = controller.image;
    final bytes = controller.drawingBytes;
    final box = figure.mask.bounds;
    Widget content = const SizedBox.shrink();
    if (image != null && bytes != null && box != null) {
      content = FittedBox(
        child: SizedBox(
          width: box.width.toDouble(),
          height: box.height.toDouble(),
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: 0,
              minHeight: 0,
              maxWidth: double.infinity,
              maxHeight: double.infinity,
              child: Transform.translate(
                offset: Offset(-box.x.toDouble(), -box.y.toDouble()),
                child: SizedBox(
                  width: image.width.toDouble(),
                  height: image.height.toDouble(),
                  child: Image.memory(bytes,
                      fit: BoxFit.fill,
                      gaplessPlayback: true,
                      errorBuilder: (_, __, ___) =>
                          ColoredBox(color: drawingMatColourOf(context))),
                ),
              ),
            ),
          ),
        ),
      );
    }
    final overlay = overlayColoursOf(context);
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: drawingMatColourOf(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Color(overlay.colour(figure.key)), width: 3),
      ),
      child: content,
    );
  }
}
