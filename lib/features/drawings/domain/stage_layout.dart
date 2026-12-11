// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'drawing.dart';
import 'figure.dart';
import 'figure_orientation.dart';
import 'ids.dart';
import 'scenery_layout.dart';

/// The theater's stage proportions and base figure height (ADR-0007), as the original setup and
/// the stage set editor use them. Mirrors the theater's stage geometry; drawings can't depend on the
/// theater module.
abstract final class StageFrame {
  /// Width / height of the stage (16:9).
  static const aspectRatio = 16 / 9;

  /// A figure at scale 1 is this share of the stage height tall.
  static const figureHeightShare = 0.35;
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
