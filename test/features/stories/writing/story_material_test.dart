// SPDX-License-Identifier: AGPL-3.0-or-later

// What a story brief names, read from the libraries (plan script-author, T3): the chosen stage
// sets and per figure its facts from the figure catalog; a figure or stage set that is gone is
// left out. Synthetic figures only.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_analysis.dart';
import 'package:kritzel_theater/features/stories/writing/data/story_material.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import 'writing_fixtures.dart';
import 'look_vocabulary_fixture.dart';
import '../playwright/craft_deck_fixture.dart';

Figure _figure(String id, String drawing,
        {DefaultRole role = DefaultRole.actor,
        String? name,
        FigureOrientation orientation = FigureOrientation.sideRight,
        bool plate = false}) =>
    Figure(
      id: FigureId(id),
      drawing: DrawingId(drawing),
      defaultRole: role,
      name: name,
      orientation: orientation,
      box: PixelBox(x: 0, y: 0, width: 10, height: 10),
      createdAt: created,
      tags: const ['lieblings'],
      plate: plate ? const AllCutOutsRemoved() : null,
    );

final class _Catalog implements FigureCatalog {
  final reads = <String>[];

  final _figures = {
    'rabbit': _figure('rabbit', 'meadow', name: 'Hoppel'),
    'ball': _figure('ball', 'meadow', role: DefaultRole.movable),
    'tree': _figure('tree', 'meadow', role: DefaultRole.fixed),
    'owl': _figure('owl', 'owl',
        role: DefaultRole.fixed, orientation: FigureOrientation.front),
    'plate-meadow':
        _figure('plate-meadow', 'meadow', role: DefaultRole.fixed, plate: true),
    // The chosen cat is gone.
    'knight': _figure('knight', 'castle', name: 'Ritter Kunibert'),
    'cow': _figure('cow', 'farm', name: 'Muh'),
  };

  @override
  Future<Figure?> figure(FigureId id) async => _figures[id.value];

  @override
  Future<FigureMetadata?> figureMetadata(FigureId id) async =>
      id.value == 'knight'
          ? FigureMetadata(
              description: FigureDescription(
                  what: 'Ritter',
                  tags: TagSet.fromPrefixed(const ['kind:knight']),
                  source: DescriptionSource.ai))
          : id.value == 'rabbit'
              ? FigureMetadata(
                  description: FigureDescription(
                      what: 'Hase',
                      summary: 'Ein weißer Hase.',
                      sizeClass: SizeClass.small,
                      tags: TagSet.fromPrefixed(const ['kind:animal']),
                      source: DescriptionSource.ai))
              : null;

  @override
  Future<List<FigureEntry>> figureEntries() async => [
        for (final f in _figures.values)
          if (!f.isPlate)
            FigureEntry(f,
                metadata: await figureMetadata(f.id),
                drawing: await drawingMetadata(f.drawing)),
      ];

  @override
  Future<DrawingMetadata?> drawingMetadata(DrawingId id) async {
    reads.add(id.value);
    return id.value == 'meadow'
        ? DrawingMetadata(
            description: DrawingDescription(
                title: 'Die Wiese',
                tags: TagSet.fromPrefixed(
                    const ['technique:crayon', 'style:scribbly']),
                source: DescriptionSource.ai))
        : null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Sets implements StageSetLibrary {
  @override
  Future<StageSet?> stageSet(StageSetId id) async =>
      id.value == 'set1' ? meadowSet() : null;

  @override
  Future<List<StageSet>> stageSets() async => [meadowSet()];

  @override
  Future<StoredStageSetDescription?> description(StageSetId id) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('the brief\'s stage sets and figures, read into facts', () async {
    final catalog = _Catalog();
    final build = await StoryMaterial(catalog, _Sets(),
            looks: shippedVocabulary, deck: shippedDeck)
        .build(
            StoryBrief(
              prompt: 'Hoppel sucht seinen Ball.',
              stageSets: const [StageSetId('set1'), StageSetId('gone')],
              figures: const [FigureRef('cat')],
            ),
            language: 'de');
    final request = (build as StoryRequestReady).request;

    expect(request.places.map((p) => p.ref.id), ['set1/a', 'set1/b']);
    // The gone cat is left out; the placed figures are in.
    expect(request.figures.map((f) => f.ref.id),
        ['rabbit', 'ball', 'tree', 'owl']);
    final rabbit = request.figures.first.facts!;
    expect(rabbit.name, 'Hoppel');
    expect(rabbit.role, StageRole.actor);
    expect(rabbit.what, 'Hase');
    expect(rabbit.sizeClass, 'small');
    expect(rabbit.tags, ['kind:animal', 'lieblings']);
    expect(rabbit.looks, 'right');
    expect(rabbit.startScale, lessThan(1));
    expect(rabbit.drawingTitle, 'Die Wiese');
    expect(rabbit.drawingTechnique, ['crayon']);
    expect(rabbit.drawingStyle, ['scribbly']);
    expect(request.figure('f4')!.facts!.looks, 'front');
    expect(request.figure('f2')!.facts!.role, StageRole.movable);
    // Each drawing is read once.
    expect(catalog.reads, unorderedEquals(['meadow', 'owl']));
    expect(request.inputText, contains('technique crayon'));
    // The plate screen a is painted from is read too (its drawing's title and look).
    expect(request.inputText, contains('painted from the drawing "Die Wiese"'));
  });

  test('with the library: candidates scored by the prompt, marked optional',
      () async {
    final build = await StoryMaterial(_Catalog(), _Sets(),
            looks: shippedVocabulary, deck: shippedDeck)
        .build(StoryBrief(prompt: 'Eine Rittergeschichte', figures: const []),
            language: 'de', withLibrary: true);
    final request = (build as StoryRequestReady).request;
    // The meadow's figures come with its stage set; of the others the knight first (the
    // prompt names it), then the rest; plates never.
    final ids = [for (final f in request.figures) f.ref.id];
    expect(ids.indexOf('knight'), lessThan(ids.indexOf('cow')));
    expect(request.figures.every((f) => f.optional), isTrue);
    expect(
        request.figures.map((f) => f.ref.id), isNot(contains('plate-meadow')));
    // The meadow stage set is offered too, with its screens.
    expect(request.places.every((p) => p.optional), isTrue);
    expect(request.places, hasLength(2));
    expect(request.brief.figures, isEmpty);
  });

  test('without the library: no candidates', () async {
    final build = await StoryMaterial(_Catalog(), _Sets(),
            looks: shippedVocabulary, deck: shippedDeck)
        .build(StoryBrief(prompt: 'Eine Rittergeschichte'), language: 'de');
    final request = (build as StoryRequestReady).request;
    expect(request.figures, isEmpty);
    expect(request.places, isEmpty);
  });

  test('a written story\'s script brings what it uses into the request',
      () async {
    final script = StoryScript(
      cast: [
        CastMember(
            id: const RoleId('ritter'),
            name: 'Kunibert',
            figure: const FigureRef('knight')),
      ],
      scenes: [
        Scene(
            id: 's1',
            backdrop: ScreenBackdrop(
                screenRefOf(const StageSetId('set1'), const ScreenId('b'))),
            timeline: const [
              SayStep(Narrator(), 'Hallo.'),
            ]),
      ],
    );
    final build = await StoryMaterial(_Catalog(), _Sets(),
            looks: shippedVocabulary, deck: shippedDeck)
        .build(StoryBrief(prompt: 'Ritter'), language: 'de', script: script);
    final request = (build as StoryRequestReady).request;
    expect(request.figures.first.ref, const FigureRef('knight'));
    expect(request.figures.first.optional, isFalse);
    expect(request.places.map((p) => p.ref.id), ['set1/a', 'set1/b']);
  });

  test('drawingsOf: the stage sets\' plates, then the figures\' drawings',
      () async {
    final drawings = await StoryMaterial(_Catalog(), _Sets(),
            looks: shippedVocabulary, deck: shippedDeck)
        .drawingsOf(const [StageSetId('set1')],
            figures: const [FigureRef('owl'), FigureRef('gone')]);
    expect(drawings, const [DrawingRef('meadow'), DrawingRef('owl')]);
  });
}
