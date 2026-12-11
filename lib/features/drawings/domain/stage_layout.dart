// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'drawing.dart';
import 'figure.dart';
import 'figure_orientation.dart';
import 'ids.dart';
import 'scenery_layout.dart';

/// The theater's stage proportions and base figure height (ADR-0007), as the composer and the
/// original setup use them. Mirrors the theater's stage geometry; drawings can't depend on the
/// theater module.
abstract final class StageFrame {
  /// Width / height of the stage (16:9).
  static const aspectRatio = 16 / 9;

  /// A figure at scale 1 is this share of the stage height tall.
  static const figureHeightShare = 0.35;
}

/// Where the composer's "arrange" puts the feet of the elements (share of the stage height).
const arrangeGroundLine = 0.8;

/// The tallest arranged element is at most this share of the stage height.
const arrangeMaxHeightShare = 0.8;

/// A background element to arrange: a figure and the height of the drawing it was cut out of.
typedef ArrangeElement = ({Figure figure, int drawingHeightPx});

/// The composer's "arrange": places [elements] on a ground line.
///
/// Each element is as tall on the stage as on its sheet (its box height / its drawing's
/// height), all scaled down together if the tallest would exceed [arrangeMaxHeightShare] of
/// the stage. Sorted by height, tallest first (painted at the back); spread evenly along the
/// stage at the ground line [arrangeGroundLine]. Scales are clamped to the layout limits; at
/// most [LayoutLimits.maxItems] elements are placed (the tallest ones). Each gets its drawn look
/// ([FigureOrientation.drawnLook]: a side view's own, right for the others, so a figure drawn from
/// above is shown pointing right; layouts have no "as drawn" look, see ADR-0012).
List<LayoutItem> autoArrange(List<ArrangeElement> elements) {
  if (elements.isEmpty) return const [];
  double share(ArrangeElement e) =>
      e.figure.box.height / math.max(1, e.drawingHeightPx);
  final sorted = [...elements]..sort((a, b) => share(b).compareTo(share(a)));
  final placed = sorted.take(LayoutLimits.maxItems).toList();
  final tallest = share(placed.first);
  final shrink =
      tallest > arrangeMaxHeightShare ? arrangeMaxHeightShare / tallest : 1.0;
  return [
    for (var i = 0; i < placed.length; i++)
      LayoutItem(
        figure: placed[i].figure.id,
        x: 0.1 + 0.8 * (i + 0.5) / placed.length,
        y: arrangeGroundLine,
        scale: (share(placed[i]) * shrink / StageFrame.figureHeightShare)
            .clamp(LayoutLimits.minScale, LayoutLimits.maxScale),
        facing: placed[i].figure.orientation.drawnLook,
      ),
  ];
}

/// A figure of a drawing's original setup, at its place on the stage: [x] is its centre and
/// [y] its foot line (0..1 of the stage), [scale] relative to the base figure height.
typedef SetupFigure = ({
  FigureId figure,
  SuggestedRole role,
  double x,
  double y,
  double scale,
  StageFacing facing,
});

/// The original setup of [drawing]: its characters and props at their places, for a stage
/// that shows the drawing contained and centred (like an image backdrop).
///
/// A figure's place is the centre-bottom of its box through that fit; its scale is its box
/// height on the stage relative to the base figure height ([StageFrame.figureHeightShare]),
/// clamped to [LayoutLimits.minScale]..[LayoutLimits.maxScale]. Scenery is part of the
/// backdrop and left out, and so are figures for which [available] is false (their sprite file
/// is missing). Figures keep their order and get their drawn look ([FigureOrientation.drawnLook]; a
/// figure drawn from above points right until it moves, see ADR-0012).
List<SetupFigure> originalSetup(Drawing drawing, Iterable<Figure> figures,
        {bool Function(Figure figure)? available}) =>
    [
      for (final figure in figures)
        if (figure.role.isActor && (available?.call(figure) ?? true))
          if (originalPlace(drawing, figure)
              case (:final x, :final y, :final scale))
            (
              figure: figure.id,
              role: figure.role,
              x: x,
              y: y,
              scale: scale,
              facing: figure.orientation.drawnLook,
            ),
    ];

/// Where [figure] (cut out of [drawing]) stands on a stage that shows [drawing] contained and
/// centred: its centre [x] and foot line [y] (0..1 of the stage) through that fit, and its
/// [scale] (its box height on the stage relative to [StageFrame.figureHeightShare]), clamped to
/// [LayoutLimits.minScale]..[LayoutLimits.maxScale].
({double x, double y, double scale}) originalPlace(
    Drawing drawing, Figure figure) {
  // The stage in units of its height: StageFrame.aspectRatio × 1.
  const stageWidth = StageFrame.aspectRatio;
  final fit = math.min(stageWidth / drawing.widthPx, 1 / drawing.heightPx);
  final left = (stageWidth - drawing.widthPx * fit) / 2;
  final top = (1 - drawing.heightPx * fit) / 2;
  return (
    x: ((left + (figure.box.x + figure.box.width / 2) * fit) / stageWidth)
        .clamp(0.0, 1.0),
    y: (top + (figure.box.y + figure.box.height) * fit).clamp(0.0, 1.0),
    scale: (figure.box.height * fit / StageFrame.figureHeightShare)
        .clamp(LayoutLimits.minScale, LayoutLimits.maxScale),
  );
}

/// A backdrop the family picked in the library, for a show on the stage (`stories` turns it
/// into a scene backdrop).
sealed class StageBackdrop {
  const StageBackdrop();
}

/// A whole drawing (scanned or actor-free) as the backdrop.
final class DrawingStageBackdrop extends StageBackdrop {
  const DrawingStageBackdrop(this.drawing);

  final DrawingId drawing;

  @override
  bool operator ==(Object other) =>
      other is DrawingStageBackdrop && other.drawing == drawing;

  @override
  int get hashCode => drawing.hashCode;
}

/// A saved backdrop (ADR-0013), played from its flat image.
final class SavedStageBackdrop extends StageBackdrop {
  const SavedStageBackdrop(this.backdrop);

  final BackdropId backdrop;

  @override
  bool operator ==(Object other) =>
      other is SavedStageBackdrop && other.backdrop == backdrop;

  @override
  int get hashCode => backdrop.hashCode;
}

/// A scanned drawing's original setup: its actor-free version as the backdrop and its
/// characters and props at their places ([originalSetup]).
final class OriginalSetupBackdrop extends StageBackdrop {
  const OriginalSetupBackdrop(this.drawing);

  final DrawingId drawing;

  @override
  bool operator ==(Object other) =>
      other is OriginalSetupBackdrop && other.drawing == drawing;

  @override
  int get hashCode => drawing.hashCode;
}
