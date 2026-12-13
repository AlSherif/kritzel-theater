// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

import '../domain/stage_preview.dart';
import '../domain/stage_set.dart';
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

/// The backdrop of a paper or image [choice]: plain paper, or the drawing as an image backdrop
/// (null if it is gone).
Future<Backdrop?> resolveBackdrop(
    ShowChoice choice, DrawingLibrary library) async {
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
