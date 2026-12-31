// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'stage_theater_images.dart';

/// A library figure as an extra show figure: it enters and acts (ADR-0011): it says hello if it
/// makes sounds ([Figure.makesSounds]), else it wiggles.
ShowFigure showFigure(Figure figure) => ShowFigure(
      figure: FigureRef(figure.id.value),
      name: figure.name,
      speaks: figure.makesSounds,
      acts: true,
      facing: scriptFacing(figure.orientation.drawnLook),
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

/// A whole scanned drawing as the backdrop.
final class ImageShow extends ShowChoice {
  const ImageShow(this.drawing);

  final DrawingId drawing;

  @override
  bool operator ==(Object other) =>
      other is ImageShow && other.drawing == drawing;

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

/// The light words of the library's [figures] (a figure without one gives none): with those of a
/// show's pictures they suggest its time of day (`showLook`). Only a hint: a figure that can't
/// be read gives none.
Future<List<String>> figureLightKinds(
    Iterable<FigureId> figures, FigureCatalog library) async {
  final kinds = <String>[];
  for (final id in figures) {
    try {
      final description = (await library.figureMetadata(id))?.description;
      if (lightWordsOf(description?.tags) case final light?) {
        kinds.add(light.kind);
      }
    } catch (_) {
      // The show plays without it.
    }
  }
  return kinds;
}

/// The light words the background [plates] still show ([FigureCatalog.lights] of each plate): a
/// way's repeating tiles, which scroll by without lights of their own on the stage. Only a hint
/// (see [figureLightKinds]).
Future<List<String>> plateLightKinds(
    Iterable<FigureId> plates, FigureCatalog library) async {
  final kinds = <String>[];
  for (final id in plates) {
    try {
      if (await library.figure(id) case final plate?) {
        kinds.addAll([
          for (final l in await library.lights(plate.drawing, plate: id))
            l.light.kind,
        ]);
      }
    } catch (_) {
      // The show plays without it.
    }
  }
  return kinds;
}

/// The light words a whole [drawing] shows: those still painted on its automatic plate
/// ([FigureCatalog.lights]) and those of its [cutOuts], which the whole drawing shows as well.
Future<List<String>> drawingLightKinds(DrawingId drawing,
    Iterable<FigureId> cutOuts, FigureCatalog library) async {
  final painted = <String>[];
  try {
    painted.addAll([
      for (final l in await library.lights(drawing)) l.light.kind,
    ]);
  } catch (_) {
    // Only a hint (see [figureLightKinds]).
  }
  return [...painted, ...await figureLightKinds(cutOuts, library)];
}

/// The backdrop of a paper or image [choice]: plain paper, or the drawing as an image backdrop
/// (null if it is gone).
Future<Backdrop?> resolveBackdrop(
    ShowChoice choice, FigureCatalog library) async {
  switch (choice) {
    case PaperShow():
      return Backdrop.paper;
    case StageSetShow():
      throw ArgumentError('A stage set is resolved by its show builder');
    case ImageShow(:final drawing):
      if (await library.drawing(drawing) == null) return null;
      return ImageBackdrop(DrawingRef(drawing.value));
  }
}
