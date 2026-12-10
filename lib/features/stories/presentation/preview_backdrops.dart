// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

import '../domain/stage_preview.dart';

/// A backdrop picked in the library, resolved for the show: the scene backdrop plus the
/// figures that start in place (an original setup's suggested actors and props).
typedef ResolvedBackdrop = ({Backdrop backdrop, List<ShowFigure> inPlace});

/// The script facing that shows a figure drawn looking to [drawn] looking to [wanted] (the
/// theater mirrors a sprite that faces left).
Facing stageFacing(FigureFacing drawn, FigureFacing wanted) =>
    drawn == wanted ? Facing.right : Facing.left;

/// A scenery layout as a canvas backdrop: the fill, and the items back to front. A canvas
/// holds at most [ScriptLimits.maxBackdropItems] items; extra ones at the back are left out.
CanvasBackdrop layoutBackdrop(
    SceneryLayout layout, Map<FigureId, Figure> figures) {
  final items = [
    for (final item in layout.items)
      if (figures[item.figure] case final figure?)
        BackdropItem(
          figure: FigureRef(item.figure.value),
          at: StagePoint(item.x, item.y),
          scale: item.scale
              .clamp(ScriptLimits.minItemScale, ScriptLimits.maxItemScale),
          facing: stageFacing(figure.facing, item.facing),
        ),
  ];
  final kept = items.length > ScriptLimits.maxBackdropItems
      ? items.sublist(items.length - ScriptLimits.maxBackdropItems)
      : items;
  return CanvasBackdrop(
    fill: switch (layout.fill) {
      SolidLayoutFill(:final argb) => SolidFill(argb),
      GradientLayoutFill(:final topArgb, :final bottomArgb) =>
        GradientFill(topArgb: topArgb, bottomArgb: bottomArgb),
    },
    items: kept,
  );
}

/// The figure of the library as a show figure (entering unless [at] is given). Any figure may
/// be cast (ADR-0011): an entering one always acts (says hello if it [Figure.speaks], else it
/// wiggles); one in place of an original setup acts only if it is a suggested actor, so its
/// props just stand and bounce along.
ShowFigure showFigure(Figure figure,
        {StagePoint? at, double scale = 1.0, FigureFacing? facing}) =>
    ShowFigure(
      figure: FigureRef(figure.id.value),
      name: figure.name,
      speaks: figure.speaks,
      acts: at == null || figure.role == SuggestedRole.actor,
      at: at,
      scale: scale,
      facing: stageFacing(figure.facing, facing ?? figure.facing),
    );

/// Resolves [choice] with the library: a drawing becomes an image backdrop, a layout a
/// canvas; an original setup becomes the drawing's actor-free version (made if needed; the
/// drawing itself if it can't be made) with its suggested actors and props in place. Null if what
/// it names is gone.
Future<ResolvedBackdrop?> resolveBackdrop(StageBackdrop choice,
    DrawingLibrary library, ActorFreeBackdrops actorFree) async {
  switch (choice) {
    case DrawingStageBackdrop(:final drawing):
      if (await library.drawing(drawing) == null) return null;
      return (
        backdrop: ImageBackdrop(DrawingRef(drawing.value)),
        inPlace: const <ShowFigure>[]
      );
    case LayoutStageBackdrop(:final layout):
      final found = await library.layout(layout);
      if (found == null) return null;
      final figures = {for (final f in await library.figures()) f.id: f};
      return (
        backdrop: layoutBackdrop(found, figures),
        inPlace: const <ShowFigure>[]
      );
    case OriginalSetupBackdrop(:final drawing):
      final source = await library.drawing(drawing);
      if (source == null) return null;
      final free = await actorFree.forDrawing(drawing);
      final figures = await library.figures(drawing: drawing);
      // Placed only if it was painted out (mask) and can be shown (sprite).
      final withSprite = <FigureId>{
        for (final f in figures)
          if (await library.spriteBytes(f.id) != null &&
              await library.maskBytes(f.id) != null)
            f.id
      };
      final byId = {for (final f in figures) f.id: f};
      final setup = originalSetup(source, figures,
          available: (f) => withSprite.contains(f.id));
      return (
        backdrop: ImageBackdrop(DrawingRef((free ?? source).id.value)),
        inPlace: [
          for (final placed in setup)
            showFigure(byId[placed.figure]!,
                at: StagePoint(placed.x, placed.y),
                scale: placed.scale,
                facing: placed.facing),
        ],
      );
  }
}
