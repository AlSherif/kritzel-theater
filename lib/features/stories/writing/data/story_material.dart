// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

import '../../library/library.dart' show StoryBrief;
import '../../script/script.dart';
import '../../stage_sets/stage_sets.dart';
import '../domain/story_request.dart';
import '../domain/story_request_source.dart';

/// Reads what a [StoryBrief] names from the libraries and builds its [StoryRequest] (plan
/// script-author, Decision 3): the chosen stage sets from the [StageSetLibrary], and per figure
/// (chosen, or placed on a chosen screen) its facts from `drawings`' [FigureCatalog]: name,
/// default role, what it is, its tags, how it is drawn, its size class and its drawing's title,
/// style and technique. Only text leaves the device later; a figure or stage set that is gone
/// is left out.
final class StoryMaterial implements StoryRequestSource {
  StoryMaterial(this._catalog, this._stageSets);

  final FigureCatalog _catalog;
  final StageSetLibrary _stageSets;

  /// The request for [brief] in [language].
  @override
  Future<StoryRequestBuild> build(StoryBrief brief,
      {required String language}) async {
    final sets = <StageSet>[
      for (final id in brief.stageSets)
        if (await _stageSets.stageSet(id) case final set?) set,
    ];
    final refs = <FigureRef>{
      ...brief.figures,
      for (final set in sets)
        for (final screen in set.screens) ...[
          for (final placed in screen.figures) placed.figure,
          // The plate a screen is painted from: its drawing's look and title.
          if (screen.base case PlateScreenBase(:final plate)) plate,
        ],
    };
    final facts = <FigureRef, FigureFacts>{};
    final drawings = <DrawingId, DrawingDescriptionText?>{};
    for (final ref in refs) {
      if (await factsOf(ref, drawings) case final f?) facts[ref] = f;
    }
    return buildStoryRequest(brief,
        language: language, stageSets: sets, facts: facts);
  }

  /// The drawings behind [stageSets]' screens (their plates' drawings), in order, each once:
  /// with the picked pictures, a story's `sources` (its card's picture). A gone stage set or
  /// plate is left out.
  @override
  Future<List<DrawingRef>> drawingsOf(List<StageSetId> stageSets) async {
    final found = <DrawingRef>{};
    for (final id in stageSets) {
      final set = await _stageSets.stageSet(id);
      for (final screen in set?.screens ?? const <StageScreen>[]) {
        if (screen.base case PlateScreenBase(:final plate)) {
          if (await _catalog.figure(FigureId(plate.id)) case final figure?) {
            found.add(DrawingRef(figure.drawing.value));
          }
        }
      }
    }
    return [...found];
  }

  /// The facts of the figure [ref] names; null when it is gone. [drawings] caches what was read
  /// of each drawing.
  Future<FigureFacts?> factsOf(
      FigureRef ref, Map<DrawingId, DrawingDescriptionText?> drawings) async {
    final id = FigureId(ref.id);
    final figure = await _catalog.figure(id);
    if (figure == null) return null;
    final description = (await _catalog.figureMetadata(id))?.description;
    final drawing = drawings.containsKey(figure.drawing)
        ? drawings[figure.drawing]
        : drawings[figure.drawing] = await _drawingText(figure.drawing);
    final plate = figure.plate != null;
    final sizeClass = description?.sizeClass?.name;
    return FigureFacts(
      name: figure.name,
      role: switch (figure.defaultRole) {
        DefaultRole.fixed => StageRole.fixed,
        DefaultRole.movable => StageRole.movable,
        DefaultRole.actor => StageRole.actor,
      },
      makesSounds: figure.makesSounds,
      what: description?.what,
      summary: description?.summary,
      sizeClass: sizeClass,
      tags: [...?description?.tags.prefixed, ...figure.tags],
      looks: switch (figure.orientation.view) {
        FigureView.side => figure.orientation.drawnLook.name,
        FigureView.top => 'top',
        FigureView.front => 'front',
        FigureView.none => null,
      },
      startScale: placedStartScale(
          plate: plate,
          sizeClass: sizeClass,
          baseHeightShare: StageFrame.figureHeightShare,
          live: true),
      drawingTitle: drawing?.title,
      drawingStyle: drawing?.style ?? const [],
      drawingTechnique: drawing?.technique ?? const [],
      plate: plate,
    );
  }

  Future<DrawingDescriptionText?> _drawingText(DrawingId id) async {
    final description = (await _catalog.drawingMetadata(id))?.description;
    if (description == null) return null;
    return (
      title: description.title,
      style: description.tags.words[TagCategory.style] ?? const [],
      technique: description.tags.words[TagCategory.technique] ?? const [],
    );
  }
}

/// What a story request uses of a drawing's description.
typedef DrawingDescriptionText = ({
  String? title,
  List<String> style,
  List<String> technique,
});
