// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

import '../domain/stage_preview.dart';
import '../domain/stage_set.dart';
import 'stage_theater_images.dart';

/// A backdrop picked in the library, resolved for the show: the scene backdrop plus the
/// figures that start in place (an original setup's suggested actors and props).
typedef ResolvedBackdrop = ({Backdrop backdrop, List<ShowFigure> inPlace});

/// The figure of the library as a show figure (entering unless [at] is given). Any figure may
/// be cast (ADR-0011): an entering one always acts (says hello if it [Figure.speaks], else it
/// wiggles); one in place of an original setup acts only if it is a suggested actor, so its
/// props just stand and bounce along.
ShowFigure showFigure(Figure figure,
        {StagePoint? at, double scale = 1.0, StageFacing? facing}) =>
    ShowFigure(
      figure: FigureRef(figure.id.value),
      name: figure.name,
      speaks: figure.speaks,
      acts: at == null || figure.role == SuggestedRole.actor,
      at: at,
      scale: scale,
      facing: scriptFacing(facing ?? figure.orientation.drawnLook),
    );

/// What the family picked to play on in "try on stage".
sealed class ShowChoice {
  const ShowChoice();
}

/// Plain paper.
final class PaperShow extends ShowChoice {
  const PaperShow();

  @override
  bool operator ==(Object other) => other is PaperShow;

  @override
  int get hashCode => (PaperShow).hashCode;
}

/// A whole drawing (scanned or actor-free) as the backdrop.
final class ImageShow extends ShowChoice {
  const ImageShow(this.drawing);

  final DrawingId drawing;

  @override
  bool operator ==(Object other) =>
      other is ImageShow && other.drawing == drawing;

  @override
  int get hashCode => drawing.hashCode;
}

/// A scanned drawing's original setup: its actor-free version as the backdrop and its
/// characters and props at their places (kept until plan default-roles replaces it).
final class OriginalSetupShow extends ShowChoice {
  const OriginalSetupShow(this.drawing);

  final DrawingId drawing;

  @override
  bool operator ==(Object other) =>
      other is OriginalSetupShow && other.drawing == drawing;

  @override
  int get hashCode => drawing.hashCode;
}

/// A stage set (ADR-0015): its flat image with its live figures in place.
final class StageSetShow extends ShowChoice {
  const StageSetShow(this.stageSet);

  final StageSetId stageSet;

  @override
  bool operator ==(Object other) =>
      other is StageSetShow && other.stageSet == stageSet;

  @override
  int get hashCode => stageSet.hashCode;
}

/// Resolves an image or original-setup [choice] with the library: a drawing becomes an image
/// backdrop; an original setup becomes the drawing's actor-free version (made if needed; the
/// drawing itself if it can't be made) with its suggested actors and props in place. Null if
/// what it names is gone.
Future<ResolvedBackdrop?> resolveBackdrop(ShowChoice choice,
    DrawingLibrary library, ActorFreeBackdrops actorFree) async {
  switch (choice) {
    case PaperShow():
      return (backdrop: Backdrop.paper, inPlace: const <ShowFigure>[]);
    case StageSetShow():
      throw ArgumentError('A stage set is resolved by its show builder');
    case ImageShow(:final drawing):
      if (await library.drawing(drawing) == null) return null;
      return (
        backdrop: ImageBackdrop(DrawingRef(drawing.value)),
        inPlace: const <ShowFigure>[]
      );
    case OriginalSetupShow(:final drawing):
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
