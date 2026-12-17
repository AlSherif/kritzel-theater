// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/drawings/drawings.dart';

import '../../domain/stage_set.dart';
import '../../domain/stage_set_analysis.dart';
import '../../domain/stage_set_flats.dart';

/// What the stage set analysis sends for [set] (plan stage-set-drafts, Decision 4): each scene
/// painted with its base and every placed figure (live ones too: the AI sees the whole scene),
/// the ways between the scenes, and per placed figure its name (the stage set's, else the
/// library's), its stage role and what the AI scan or the family said about it (what it is, its
/// description, its tags). Nothing else about the drawings is sent. A figure whose library
/// figure is gone is left out (it isn't painted either).
Future<StageSetAnalysisInput> stageSetAnalysisInput(StageSet set,
    {required FlatPainter painter,
    required DrawingLibrary library,
    required String language}) async {
  final scenes = <Uint8List>[];
  final figures = <SceneFigureText>[];
  for (final (index, screen) in set.screens.indexed) {
    scenes
        .add(await painter.paint((base: screen.base, figures: screen.figures)));
    for (final placed in screen.figures) {
      final id = FigureId(placed.figure.id);
      final figure = await library.figure(id);
      if (figure == null) continue;
      final description = (await library.figureMetadata(id))?.description;
      figures.add(SceneFigureText(
        scene: index,
        name: placed.name ?? figure.name,
        role: placed.role,
        what: description?.what,
        summary: description?.summary,
        tags: description?.tags.prefixed ?? const [],
      ));
    }
  }
  return StageSetAnalysisInput(
    scenes: scenes,
    ways: <ScreenDirection>[
      for (final screen in set.screens.skip(1))
        screen.way?.toward ?? ScreenDirection.right,
    ],
    figures: figures,
    language: language,
  );
}
