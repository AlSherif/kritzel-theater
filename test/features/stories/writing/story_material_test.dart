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
import 'package:kritzel_theater/features/stories/writing/data/story_material.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import 'writing_fixtures.dart';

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
  };

  @override
  Future<Figure?> figure(FigureId id) async => _figures[id.value];

  @override
  Future<FigureMetadata?> figureMetadata(FigureId id) async =>
      id.value == 'rabbit'
          ? FigureMetadata(
              description: FigureDescription(
                  what: 'Hase',
                  summary: 'Ein weißer Hase.',
                  sizeClass: SizeClass.small,
                  tags: TagSet.fromPrefixed(const ['kind:animal']),
                  source: DescriptionSource.ai))
          : null;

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
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('the brief\'s stage sets and figures, read into facts', () async {
    final catalog = _Catalog();
    final build = await StoryMaterial(catalog, _Sets()).build(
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
}
