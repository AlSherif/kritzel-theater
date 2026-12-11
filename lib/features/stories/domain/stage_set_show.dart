// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/story_script/story_script.dart';

import 'stage_preview.dart';
import 'stage_set.dart';

/// The live figures of [screen] split into the [cast] of a show and the [overflow] that is
/// painted still into a preview flat (ADR-0015).
typedef StageSetCast = ({List<PlacedFigure> cast, List<PlacedFigure> overflow});

/// The live figures of [screen] whose library figure is [available], ordered actors first,
/// then fixed figures that make sounds, then movable ones (each in screen order), split at the
/// cast limit: at most [ScriptLimits.maxCharacters] - [extras] are cast (until M4 raises the
/// limit), the rest overflow.
StageSetCast stageSetCast(StageScreen screen,
    {int extras = 0, bool Function(FigureRef figure)? available}) {
  final live = [
    for (final f in screen.figures)
      if (f.isLive && (available?.call(f.figure) ?? true)) f
  ];
  final ordered = [
    for (final f in live)
      if (f.role == StageRole.actor) f,
    for (final f in live)
      if (f.role == StageRole.fixed) f,
    for (final f in live)
      if (f.role == StageRole.movable) f,
  ];
  final room = (ScriptLimits.maxCharacters - extras)
      .clamp(0, ScriptLimits.maxCharacters);
  return (
    cast: ordered.take(room).toList(),
    overflow: ordered.skip(room).toList(),
  );
}

/// [figure] of a stage set as a figure of the show: in place from the start (grown or shrunk
/// to its size), looking where it looks; it says hello with its stage set name if it makes
/// sounds, else it wiggles; a fixed one never moves.
ShowFigure stageSetShowFigure(PlacedFigure figure) => ShowFigure(
      figure: figure.figure,
      name: figure.name,
      speaks: figure.makesSounds,
      moves: figure.role != StageRole.fixed,
      at: StagePoint(figure.x, figure.y),
      scale: figure.scale,
      facing: figure.facing,
    );

/// The "try on stage" show of [set]: one scene per screen (this release: the first one) on
/// its flat image ([flats] by screen id; paper if it has none), its [cast] live figures in
/// place (see [stageSetCast]), then the [extras] from the library entering as in
/// [buildPreviewScript].
///
/// Throws an [ArgumentError] for more than [ScriptLimits.maxCharacters] figures in all.
StoryScript buildStageSetShow(
  StageSet set, {
  required Map<ScreenId, DrawingRef> flats,
  required List<PlacedFigure> cast,
  List<ShowFigure> extras = const [],
  required ShowTexts texts,
}) {
  final screen = set.screens.first;
  return buildPreviewScript(
    backdrop: switch (flats[screen.id]) {
      final flat? => ImageBackdrop(flat),
      null => Backdrop.paper,
    },
    figures: [
      for (final f in cast) stageSetShowFigure(f),
      ...extras,
    ],
    texts: texts,
  );
}
