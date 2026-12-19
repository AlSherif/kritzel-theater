// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/backdrop_import.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

LegacyFigure legacy(String figure, DefaultRole role,
        {String? id,
        bool speaks = false,
        double scale = 1.0,
        StageFacing facing = StageFacing.right,
        String? name}) =>
    (
      id: id == null ? null : BackdropItemId(id),
      figure: FigureId(figure),
      x: 0.4,
      y: 0.9,
      scale: scale,
      facing: facing,
      name: name,
      role: role,
      makesSounds: speaks,
    );

class FakeHandover implements BackdropHandover {
  FakeHandover(this.backdrops);

  final List<LegacyBackdrop> backdrops;
  final finished = <BackdropId>[];

  /// Called before [finish] deletes (to simulate a stop between save and finish).
  void Function()? beforeFinish;

  @override
  Future<List<LegacyBackdrop>> pending() async => [
        for (final b in backdrops)
          if (!finished.contains(b.id)) b,
      ];

  @override
  Future<void> finish(BackdropId id) async {
    beforeFinish?.call();
    finished.add(id);
  }
}

class _Stop implements Exception {}

void main() {
  late Directory temp;
  late DriftStageSetLibrary library;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('import_test');
    library = DriftStageSetLibrary(StoriesDatabase(NativeDatabase.memory()),
        () async => Directory('${temp.path}/stories'));
  });

  tearDown(() async {
    await library.close();
    await temp.delete(recursive: true);
  });

  LegacyBackdrop paper() => LegacyBackdrop(
        id: const BackdropId('paper'),
        name: 'Night sky',
        tags: const ['sky'],
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 2),
        base: const LegacyPaper(
            GradientLayoutFill(topArgb: 0xFF000011, bottomArgb: 0xFF000099)),
        items: [
          legacy('moon', DefaultRole.fixed, id: 'i1', scale: 0.2),
          legacy('owl', DefaultRole.actor,
              id: 'i2', speaks: true, scale: 0.2, name: 'Owl'),
          legacy('mouse', DefaultRole.actor,
              id: 'i3', facing: StageFacing.left),
          legacy('ball', DefaultRole.movable, id: 'i4', speaks: false),
        ],
      );

  LegacyBackdrop drawing() => LegacyBackdrop(
        id: const BackdropId('drawing'),
        name: null,
        tags: const [],
        createdAt: DateTime.utc(2026, 12, 3),
        updatedAt: DateTime.utc(2026, 12, 3),
        base: LegacyDrawing(const DrawingId('d1'), [
          legacy('house', DefaultRole.fixed, name: 'House'),
          legacy('cart', DefaultRole.movable),
        ]),
        items: [legacy('knight', DefaultRole.actor, id: 'i9', speaks: true)],
      );

  test('maps paper and drawing backdrops to stage sets with the same ids',
      () async {
    final handover = FakeHandover([paper(), drawing()]);
    final refreshed = <DrawingId>[];
    final import = BackdropImport(library, handover, (d) async {
      refreshed.add(d);
      return const FigureId('plate-d1');
    });
    expect(await import.run(), 2);
    expect(handover.finished,
        [const BackdropId('paper'), const BackdropId('drawing')]);
    expect(refreshed, [const DrawingId('d1')]);

    final sky = (await library.stageSet(const StageSetId('paper')))!;
    expect(
        (sky.title, sky.createdAt), ('Night sky', DateTime.utc(2026, 12, 1)));
    expect(sky.tags, ['sky']);
    final screen = sky.screens.single;
    final fill = (screen.base as PaperScreenBase).fill as GradientFill;
    expect((fill.topArgb, fill.bottomArgb), (0xFF000011, 0xFF000099));
    final [moon, owl, mouse, ball] = screen.figures;
    expect(
        [for (final f in screen.figures) f.id.value], ['i1', 'i2', 'i3', 'i4']);
    // scenery → fixed (silent, flattened, scale kept), actor → actor, prop → movable.
    expect((moon.role, moon.makesSounds, moon.scale),
        (StageRole.fixed, false, 0.2));
    expect(
        (owl.role, owl.makesSounds, owl.name), (StageRole.actor, true, 'Owl'));
    expect(owl.scale, 0.2,
        reason: 'live figures share the painted range (ADR-0022)');
    expect((mouse.role, mouse.makesSounds, mouse.facing),
        (StageRole.actor, false, Facing.left));
    expect((ball.role, ball.makesSounds), (StageRole.movable, false));

    final fromDrawing = (await library.stageSet(const StageSetId('drawing')))!;
    final s = fromDrawing.screens.single;
    expect((s.base as PlateScreenBase).plate, const FigureRef('plate-d1'));
    // Kept figures first (behind), then the items.
    expect(
        [for (final f in s.figures) f.figure.id], ['house', 'cart', 'knight']);
    expect([for (final f in s.figures) f.role],
        [StageRole.fixed, StageRole.movable, StageRole.actor]);
    expect(s.figures.first.name, 'House');
    expect(s.figures.last.id.value, 'i9');
  });

  test('a drawing whose plate cannot be made becomes paper', () async {
    await BackdropImport(library, FakeHandover([drawing()]), (_) async => null)
        .run();
    final set = (await library.stageSet(const StageSetId('drawing')))!;
    expect(set.screens.single.base, isA<PaperScreenBase>());
  });

  test('a plate that fails to paint also becomes paper, and is handed over',
      () async {
    final handover = FakeHandover([drawing()]);
    expect(
        await BackdropImport(library, handover,
            (_) async => throw StateError('unreadable drawing')).run(),
        1);
    final set = (await library.stageSet(const StageSetId('drawing')))!;
    expect(set.screens.single.base, isA<PaperScreenBase>());
  });

  test(
      'running twice changes nothing; a stage set that exists is only finished',
      () async {
    final handover = FakeHandover([paper()]);
    final import = BackdropImport(library, handover, (_) async => null);
    await import.run();
    final first = (await library.stageSet(const StageSetId('paper')))!;
    expect(await import.run(), 0);
    expect((await library.stageSets()).length, 1);

    // Stopped between save and finish: the next run only finishes.
    final again = FakeHandover([drawing()])..beforeFinish = () => throw _Stop();
    await BackdropImport(library, again, (_) async => null).run();
    expect(again.finished, isEmpty);
    final saved = (await library.stageSet(const StageSetId('drawing')))!;
    again.beforeFinish = null;
    await BackdropImport(library, again, (_) async => null).run();
    expect(again.finished, [const BackdropId('drawing')]);
    expect((await library.stageSet(const StageSetId('drawing')))!.updatedAt,
        saved.updatedAt);
    expect((await library.stageSet(const StageSetId('paper')))!.updatedAt,
        first.updatedAt);
  });
}
