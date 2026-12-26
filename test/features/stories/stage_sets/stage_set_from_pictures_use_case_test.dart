// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/picture_stage_sets.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_from_pictures_use_case.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_library.dart'
    show StageSetLibrary;

import '../../drawings/library_tabs/library_tab_harness.dart';

// The core of "Make a stage set from pictures" as a use case (plan chain-use-cases, T3), on the
// harness's real drawing and stage set stores with a fake remover and flat painter.

class _Painter implements FlatPainter {
  bool fail = false;
  int painted = 0;

  @override
  Future<String> stamp(FlatRecipe recipe) async => 'v1';

  @override
  Future<PictureArea?> pictureArea(FlatRecipe recipe) async => null;

  @override
  Future<Uint8List> paint(FlatRecipe recipe) async {
    if (fail) throw StateError('paint failed');
    painted++;
    return Uint8List.fromList([0xFF, 0xD8, 0xFF, painted]);
  }
}

/// Fails every save.
class _FailingStageSets implements StageSetLibrary {
  @override
  Future<StageSet> save(StageSet set) async => throw StateError('disk full');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final h = LibraryTabHarness.install();
  late _Painter painter;
  late Drawing room, sheet;
  late Map<String, Figure> figures;

  setUp(() async {
    painter = _Painter();
    h.remover.painted = libraryRealJpeg;
    room = await h.library.addDrawing(libraryTestJpeg);
    sheet = await h.library.addDrawing(libraryTestJpeg);
    final saved = [
      ...await h.library.saveFigures(room.id, [
        h.draft(DefaultRole.actor, 'Mia', height: 120),
        h.draft(DefaultRole.fixed, 'Tree', height: 180, x: 80),
      ]),
      ...await h.library.saveFigures(sheet.id, [
        h.draft(DefaultRole.fixed, 'Sun', height: 60),
      ]),
    ];
    figures = {for (final f in saved) f.name!: f};
  });

  StageSetFromPictures useCase({StageSetLibrary? stageSets}) =>
      StageSetFromPictures(
          figures: h.library,
          plates: BackgroundPlates(h.library, h.remover),
          stageSets: stageSets ?? h.stageSets,
          flats: StageSetFlats(h.stageSets, painter));

  Future<List<Figure>> cutOutsOf(Drawing drawing) =>
      h.library.figures(drawing: drawing.id);

  test('choose: a plate with the taken-out parts painted out and placed',
      () async {
    final choice = await useCase().choose(
        room, await cutOutsOf(room), {figures['Mia']!.id, figures['Tree']!.id});
    expect(choice.plate.isPlate, isTrue);
    expect(choice.plate.drawing, room.id);
    expect(choice.takenOut, {figures['Mia']!.id, figures['Tree']!.id});
    // Larger behind smaller; a fixed part taken out becomes movable.
    expect([
      for (final p in choice.parts) (p.name, p.role)
    ], [
      ('Tree', StageRole.movable),
      ('Mia', StageRole.actor),
    ]);
  });

  test('choose: nothing taken out keeps the whole image, no parts', () async {
    final choice = await useCase().choose(room, await cutOutsOf(room), {});
    expect(choice.plate.isPlate, isTrue);
    expect(choice.takenOut, isEmpty);
    expect(choice.parts, isEmpty);
  });

  test('choose: a plate that can\'t be made throws PlateNotMade', () async {
    final gone = Drawing(
        id: const DrawingId('gone'),
        createdAt: DateTime.utc(2026, 12, 20),
        widthPx: 300,
        heightPx: 200);
    await expectLater(
        useCase().choose(gone, const [], {}), throwsA(isA<PlateNotMade>()));
  });

  test(
      'draft: one stage set, one screen per picture, ways to the right, '
      'the first hinted title and setting', () async {
    final u = useCase();
    final choices = [
      await u.choose(room, await cutOutsOf(room), {figures['Mia']!.id}),
      await u.choose(sheet, await cutOutsOf(sheet), {}),
    ];
    final now = DateTime.utc(2026, 12, 20, 9);
    final drafts = u.draft(choices,
        hints: [
          null,
          (takenOut: const <FigureId>{}, title: 'Sunny', setting: 'A meadow'),
        ],
        now: now);
    final set = drafts.single;
    expect(set.title, 'Sunny');
    expect(set.setting, 'A meadow');
    expect(set.createdAt, now);
    expect(set.screens, hasLength(2));
    expect(set.screens.first.way, isNull);
    expect(set.screens.last.way?.toward, ScreenDirection.right);
    expect((set.screens.first.base as PlateScreenBase).plate.id,
        choices.first.plate.id.value);
    expect(set.screens.first.figures, hasLength(1));
    expect(u.draft(const [], now: now), isEmpty);
  });

  test('draft: one per photo, each with its own hint', () async {
    final u = useCase();
    final choices = [
      await u.choose(room, await cutOutsOf(room), {}),
      await u.choose(sheet, await cutOutsOf(sheet), {}),
    ];
    final drafts = u.draft(choices,
        hints: [
          (takenOut: const <FigureId>{}, title: 'Room', setting: null),
          (takenOut: const <FigureId>{}, title: 'Sky', setting: 'Up high'),
        ],
        onePerPhoto: true,
        now: DateTime.utc(2026, 12, 20));
    expect([for (final d in drafts) d.title], ['Room', 'Sky']);
    expect([for (final d in drafts) d.screens.length], [1, 1]);
    expect(drafts.first.id, isNot(drafts.last.id));
  });

  test('save: stored, then each screen\'s flat and tile images painted',
      () async {
    final u = useCase();
    final choice = await u.choose(room, await cutOutsOf(room), {});
    final draft = u.draft([choice], now: DateTime.utc(2026, 12, 20)).single;
    final (:stageSet, :flatsFailed) = await u.save(draft);
    expect(await h.stageSets.stageSet(stageSet.id), isNotNull);
    expect(flatsFailed, isFalse);
    expect(painter.painted, greaterThan(0));
  });

  test('save: a flat that fails is reported, the stage set stays saved',
      () async {
    painter.fail = true;
    final u = useCase();
    final choice = await u.choose(room, await cutOutsOf(room), {});
    final draft = u.draft([choice], now: DateTime.utc(2026, 12, 20)).single;
    final (:stageSet, :flatsFailed) = await u.save(draft);
    expect(flatsFailed, isTrue);
    expect(await h.stageSets.stageSet(stageSet.id), isNotNull);
  });

  test('save: a store that fails throws', () async {
    final u = useCase(stageSets: _FailingStageSets());
    final choice = await u.choose(room, await cutOutsOf(room), {});
    final draft = u.draft([choice], now: DateTime.utc(2026, 12, 20)).single;
    await expectLater(u.save(draft), throwsStateError);
  });

  test('stageSetsShowing: the stage sets with a plate of the picture',
      () async {
    final u = useCase();
    final fromRoom = (await u.save(u.draft(
            [await u.choose(room, await cutOutsOf(room), {})],
            now: DateTime.utc(2026, 12, 20)).single))
        .stageSet;
    final fromSheet = (await u.save(u.draft(
            [await u.choose(sheet, await cutOutsOf(sheet), {})],
            now: DateTime.utc(2026, 12, 20)).single))
        .stageSet;
    final all = {
      for (final f in await h.library.figures(withPlates: true)) f.id: f
    };
    final sets = await h.stageSets.stageSets();
    expect([for (final s in stageSetsShowing(room.id, sets, all)) s.id],
        [fromRoom.id]);
    expect([for (final s in stageSetsShowing(sheet.id, sets, all)) s.id],
        [fromSheet.id]);
    expect(stageSetsShowing(const DrawingId('other'), sets, all), isEmpty);
  });
}
