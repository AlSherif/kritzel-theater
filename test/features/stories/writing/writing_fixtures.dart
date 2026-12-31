// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import 'look_vocabulary_fixture.dart' show shippedLookCatalog;
import '../playwright/craft_deck_fixture.dart';

// A small stage set of two screens and the library facts of its figures, for the writer's
// tests. Synthetic: no child drew or named them.

final created = DateTime.utc(2026, 12, 19);

/// Screen 1: a meadow plate with the rabbit (actor), the ball (movable) and a painted tree
/// (fixed, silent); screen 2, to the right: paper with the owl (fixed, makes sounds).
StageSet meadowSet() => StageSet(
      id: const StageSetId('set1'),
      title: 'Die Wiese',
      setting: 'eine Wiese im Sommer',
      tags: const ['sommer'],
      createdAt: created,
      updatedAt: created,
      screens: [
        StageScreen(
          id: const ScreenId('a'),
          base: const PlateScreenBase(FigureRef('plate-meadow')),
          figures: [
            PlacedFigure(
                id: const PlacedFigureId('pr'),
                figure: const FigureRef('rabbit'),
                x: 0.3,
                y: 0.8,
                scale: 0.8,
                role: StageRole.actor,
                makesSounds: true,
                name: 'Hoppel'),
            PlacedFigure(
                id: const PlacedFigureId('pb'),
                figure: const FigureRef('ball'),
                x: 0.5,
                y: 0.9,
                role: StageRole.movable,
                makesSounds: false),
            PlacedFigure(
                id: const PlacedFigureId('pt'),
                figure: const FigureRef('tree'),
                x: 0.8,
                y: 0.9,
                scale: 1.5,
                role: StageRole.fixed,
                makesSounds: false,
                name: 'Baum'),
          ],
        ),
        StageScreen(
          id: const ScreenId('b'),
          base: const PaperScreenBase(),
          way: ScreenWay(toward: ScreenDirection.right),
          figures: [
            PlacedFigure(
                id: const PlacedFigureId('po'),
                figure: const FigureRef('owl'),
                x: 0.6,
                y: 0.5,
                role: StageRole.fixed,
                makesSounds: true,
                name: 'Eule'),
          ],
        ),
      ],
    );

/// The library's facts of the set's figures, its plate and a chosen cat.
final meadowFacts = <FigureRef, FigureFacts>{
  const FigureRef('rabbit'): FigureFacts(
      name: 'Hoppel',
      what: 'Hase',
      sizeClass: 'small',
      tags: const ['kind:animal', 'character:cheeky'],
      looks: 'right',
      startScale: 0.6,
      drawingTitle: 'Wiese',
      drawingStyle: const ['scribbly'],
      drawingTechnique: const ['crayon']),
  const FigureRef('ball'): FigureFacts(
      name: 'Ball',
      role: StageRole.movable,
      makesSounds: false,
      what: 'Ball',
      drawingTitle: 'Wiese',
      drawingStyle: const ['scribbly'],
      drawingTechnique: const ['crayon']),
  const FigureRef('tree'): FigureFacts(
      name: 'Baum',
      role: StageRole.fixed,
      makesSounds: false,
      what: 'Baum',
      drawingTitle: 'Wiese',
      drawingStyle: const ['scribbly'],
      drawingTechnique: const ['crayon']),
  const FigureRef('owl'): FigureFacts(
      name: 'Eule',
      role: StageRole.fixed,
      what: 'Eule',
      drawingTitle: 'Eule',
      drawingTechnique: const ['felt_pen']),
  const FigureRef('plate-meadow'): FigureFacts(
      drawingTitle: 'Wiese',
      drawingStyle: const ['scribbly'],
      drawingTechnique: const ['crayon'],
      plate: true),
  const FigureRef('cat'): FigureFacts(
      name: 'Mimi',
      what: 'Katze',
      sizeClass: 'small',
      startScale: 0.7,
      drawingTitle: 'Katze',
      drawingTechnique: const ['paint']),
};

/// A brief over the meadow set with the cat chosen too.
StoryBrief meadowBrief({
  String? prompt = 'Hoppel sucht seinen Ball.',
  List<String> ownLines = const [],
  String? tone,
  String? genre,
  String? seed,
}) =>
    StoryBrief(
      prompt: prompt,
      ownLines: ownLinesOf(ownLines),
      tone: tone,
      genre: genre,
      seed: seed,
      stageSets: const [StageSetId('set1')],
      figures: const [FigureRef('cat')],
    );

/// The request of [brief] over the meadow set; its facts are dealt from [factDeck] (none
/// without one).
StoryRequest meadowRequest(
        {StoryBrief? brief,
        String language = 'de',
        FactDeck? factDeck,
        int factSeed = 0,
        Map<ScreenRef, List<LightTags>> lights = const {}}) =>
    switch (buildStoryRequest(brief ?? meadowBrief(),
        lights: lights,
        deck: shippedCraftDeck,
        factDeck: factDeck,
        factSeed: factSeed,
        language: language,
        stageSets: [meadowSet()],
        facts: meadowFacts,
        effects: shippedLookCatalog.writerEffects)) {
      StoryRequestReady(:final request) => request,
      StoryRequestTooMuch() => throw StateError('too much'),
    };
