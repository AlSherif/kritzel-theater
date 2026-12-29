// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

import '../../library/library.dart' show StoryBrief;
import '../../playwright/playwright_model.dart'
    show CardKinds, CraftDeck, FactDeck;
import '../../script/script.dart';
import '../../stage_sets/stage_sets.dart';
import '../domain/library_candidates.dart';
import '../domain/story_request.dart';
import '../domain/story_request_source.dart';

/// Reads what a [StoryBrief] names from the libraries and builds its [StoryRequest] (plan
/// script-author, Decision 3): the chosen stage sets from the [StageSetLibrary], and per figure
/// (chosen, or placed on a chosen screen) its facts from `drawings`' [FigureCatalog]: name,
/// default role, what it is, its tags, how it is drawn, its size class and its drawing's title,
/// style and technique. Only text leaves the device later; a figure or stage set that is gone
/// is left out.
///
/// With the library (plan story-types-b-c) it also reads every figure at once
/// ([FigureCatalog.figureEntries]), every stage set with its stored description and how often
/// each is used ([usage]), and lets the pre-selection ([libraryCandidates]) pick the optional
/// candidates; the fixed tag words' labels in the story's language come from [tagLabels]
/// (presentation data, passed in). Only known text facts go into the request; whatever this
/// version can't read stays in the stores.
///
/// The looks the writer may name come from [looks] (the theater's definitions behind the
/// `LookVocabulary` port, plan writer-looks, Decision 1), read once per request; an unwired
/// vocabulary throws, so the write fails visibly (review G5). The tone, genre and story idea
/// are dealt from the craft cards [deck] reads (the part `playwright`'s, ADR-0038), once per
/// request; the story's checked true facts are dealt from the fact cards [facts] reads
/// (plan fact-cards; without it no story gets a fact), by a seed of [factSeed] per request (a
/// random one in the app). With [lights], each place lists
/// its screen's light sources and a figure its light and glow words, so the maker and both
/// one-tap ways stage looks through the one request (review G1).
final class StoryMaterial implements StoryRequestSource {
  StoryMaterial(this._catalog, this._stageSets,
      {required LookVocabulary looks,
      required Future<CraftDeck> Function() deck,
      Future<FactDeck> Function()? facts,
      int Function()? factSeed,
      LightLookup? lights,
      ResourceUsage usage = const NoResourceUsage(),
      Map<String, String> Function(String language)? tagLabels})
      : _looks = looks,
        _deck = deck,
        _facts = facts,
        _factSeed = factSeed ?? _anySeed,
        _lights = lights,
        _usage = usage,
        _tagLabels = tagLabels ?? _noLabels;

  final FigureCatalog _catalog;
  final StageSetLibrary _stageSets;
  final LookVocabulary _looks;
  final Future<CraftDeck> Function() _deck;
  final Future<FactDeck> Function()? _facts;
  final int Function() _factSeed;

  static final _random = Random();
  static int _anySeed() => _random.nextInt(1 << 32);
  final LightLookup? _lights;
  final ResourceUsage _usage;
  final Map<String, String> Function(String language) _tagLabels;

  static Map<String, String> _noLabels(String _) => const {};

  /// The request for [brief] in [language]; [withLibrary] adds the library's candidates; with
  /// [script] (a written story), the stage sets and figures it uses join the brief's (a change
  /// round or a repair needs what the story cast from the library).
  @override
  Future<StoryRequestBuild> build(StoryBrief brief,
      {required String language,
      bool withLibrary = false,
      StoryScript? script}) async {
    // First, so an unwired vocabulary fails the request before anything else is read.
    final looks = LookChoices({
      for (final axis in LookAxis.values) axis: await _looks.entries(axis),
    });
    final effects = await _looks.effects();
    // The craft cards the story is dealt from; a card file that can't be read fails the
    // request too.
    final deck = await _deck();
    // The fact cards the story's facts are dealt from (plan fact-cards); a fact file that
    // can't be read fails the request as well.
    final factDeck = await _facts?.call();
    final setIds = <StageSetId>[...brief.stageSets];
    final figureRefs = <FigureRef>[...brief.figures];
    if (script != null) {
      final uses = scriptUses(script);
      for (final screen in uses.screens) {
        if (screenOfRef(screen)?.set case final id? when !setIds.contains(id)) {
          setIds.add(id);
        }
      }
      for (final f in uses.figures) {
        if (!figureRefs.contains(f)) figureRefs.add(f);
      }
    }
    final sets = <StageSet>[
      for (final id in setIds)
        if (await _stageSets.stageSet(id) case final set?) set,
    ];
    final facts = <FigureRef, FigureFacts>{};
    final drawings = <DrawingId, DrawingDescriptionText?>{};
    // Without a prompt, a story idea's words choose (an idea from the writer's list).
    final wish = brief.prompt ??
        deck.card(CardKinds.idea, brief.seed)?.label(language) ??
        '';
    final choice = withLibrary
        ? await _candidates(wish, language,
            ownFigures: figureRefs, ownStageSets: setIds)
        : LibraryChoice.none;
    for (final c in choice.figures) {
      facts[c.ref] = c.facts;
    }
    final refs = <FigureRef>{
      ...figureRefs,
      for (final set in [...sets, ...choice.stageSets.map((c) => c.stageSet)])
        for (final screen in set.screens) ...[
          for (final placed in screen.figures) placed.figure,
          // The plate a screen is painted from: its drawing's look and title.
          if (screen.base case PlateScreenBase(:final plate)) plate,
        ],
    };
    for (final ref in refs) {
      if (facts.containsKey(ref)) continue;
      if (await factsOf(ref, drawings) case final f?) facts[ref] = f;
    }
    final lights = <ScreenRef, List<LightTags>>{};
    if (_lights case final lookup?) {
      for (final set in [...sets, ...choice.stageSets.map((c) => c.stageSet)]) {
        for (final screen in set.screens) {
          final found = await screenLights(screen, lookup);
          if (found.isEmpty) continue;
          lights[screenRefOf(set.id, screen.id)] = [
            for (final l in found) l.light,
          ];
        }
      }
    }
    return buildStoryRequest(brief,
        language: language,
        stageSets: sets,
        facts: facts,
        deck: deck,
        factDeck: factDeck,
        factSeed: _factSeed(),
        looks: looks,
        effects: effects,
        lights: lights,
        storyFigures: [
          for (final f in figureRefs)
            if (!brief.figures.contains(f)) f,
        ],
        optionalStageSets: [
          for (final c in choice.stageSets) c.stageSet
        ],
        optionalFigures: [
          for (final c in choice.figures) c.ref
        ]);
  }

  /// The library's candidates for [prompt]: every cut-out figure and stage set with its text,
  /// scored on the device. Usage that can't be read counts as none.
  Future<LibraryChoice> _candidates(String prompt, String language,
      {required List<FigureRef> ownFigures,
      required List<StageSetId> ownStageSets}) async {
    final entries = await _catalog.figureEntries();
    final allSets = await _stageSets.stageSets();
    final figureUses = await _usesOf(ResourceKind.figure);
    final setUses = await _usesOf(ResourceKind.stageSet);
    final names = {
      for (final e in entries)
        if (e.figure.name case final name?) FigureRef(e.figure.id.value): name,
    };
    final sets = <StageSetCandidate>[];
    for (final set in allSets) {
      final description = (await _stageSets.description(set.id))?.description;
      sets.add(StageSetCandidate(
        stageSet: set,
        summary: description?.summary,
        descriptionTags: description?.tags.prefixed ?? const [],
        figureNames: [
          for (final screen in set.screens)
            for (final placed in screen.figures)
              if (placed.name ?? names[placed.figure] case final name?) name,
        ],
        uses: setUses[set.id.value] ?? 0,
      ));
    }
    return libraryCandidates(
      prompt: prompt,
      figures: [
        for (final e in entries)
          FigureCandidate(
            ref: FigureRef(e.figure.id.value),
            drawing: DrawingRef(e.figure.drawing.value),
            facts:
                factsOfEntry(e.figure, e.metadata, _drawingTextOf(e.drawing)),
            createdAt: e.figure.createdAt,
            drawingSummary: e.drawing?.description?.summary,
            uses: figureUses[e.figure.id.value] ?? 0,
          ),
      ],
      stageSets: sets,
      ownFigures: ownFigures,
      ownStageSets: ownStageSets,
      tagLabels: _tagLabels(language),
    );
  }

  Future<Map<String, int>> _usesOf(ResourceKind kind) async {
    try {
      return {
        for (final MapEntry(:key, :value)
            in (await _usage.allUses(kind)).entries)
          key.id: value.length,
      };
    } on Object {
      return const {};
    }
  }

  /// The drawings behind [stageSets]' screens (their plates' drawings), then those [figures]
  /// were cut out of, in order, each once: with the picked pictures, a story's `sources` (its
  /// card's picture). A gone stage set, plate or figure is left out.
  @override
  Future<List<DrawingRef>> drawingsOf(List<StageSetId> stageSets,
      {List<FigureRef> figures = const []}) async {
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
    for (final ref in figures) {
      if (await _catalog.figure(FigureId(ref.id)) case final figure?) {
        found.add(DrawingRef(figure.drawing.value));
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
    final metadata = await _catalog.figureMetadata(id);
    final drawing = drawings.containsKey(figure.drawing)
        ? drawings[figure.drawing]
        : drawings[figure.drawing] = await _drawingText(figure.drawing);
    return factsOfEntry(figure, metadata, drawing);
  }

  Future<DrawingDescriptionText?> _drawingText(DrawingId id) async =>
      _drawingTextOf(await _catalog.drawingMetadata(id));
}

/// What a story request uses of a drawing's description ([metadata]); null without one.
DrawingDescriptionText? _drawingTextOf(DrawingMetadata? metadata) {
  final description = metadata?.description;
  if (description == null) return null;
  return (
    title: description.title,
    style: description.tags.words[TagCategory.style] ?? const [],
    technique: description.tags.words[TagCategory.technique] ?? const [],
  );
}

/// The writer's facts of [figure] with its [metadata]'s description and its drawing's text
/// (known fields only: what this version can't read is not sent).
FigureFacts factsOfEntry(
    Figure figure, FigureMetadata? metadata, DrawingDescriptionText? drawing) {
  final description = metadata?.description;
  final plate = figure.plate != null;
  final sizeClass = description?.sizeClass?.name;
  final light = LightTags.of(description?.tags);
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
    // The light and glow words go to their own fields (plan writer-looks).
    tags: [
      for (final tag in [...?description?.tags.prefixed, ...figure.tags])
        if (!_lightTag.hasMatch(tag)) tag,
    ],
    light: light?.kind,
    glow: light?.glow ?? const [],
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

/// What a story request uses of a drawing's description.
typedef DrawingDescriptionText = ({
  String? title,
  List<String> style,
  List<String> technique,
});

final _lightTag = RegExp(r'^(lightsource|light|glow):');
