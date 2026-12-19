// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_library.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

Uint8List jpeg(List<int> body) =>
    Uint8List.fromList([0xFF, 0xD8, 0xFF, ...body]);

StageSet stageSet(String id,
        {String? title,
        List<String> tags = const [],
        List<StageScreen>? screens}) =>
    StageSet(
      id: StageSetId(id),
      title: title,
      screens: screens ??
          [
            StageScreen(
                id: const ScreenId('sc1'), base: const PaperScreenBase())
          ],
      tags: tags,
      createdAt: DateTime.utc(2020),
      updatedAt: DateTime.utc(2020),
    );

void main() {
  late Directory temp;
  late DriftStageSetLibrary library;
  var tick = 0;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('stories_test');
    library = DriftStageSetLibrary(
      StoriesDatabase(NativeDatabase.memory()),
      () async => Directory('${temp.path}/stories'),
      clock: () => DateTime.utc(2026, 12, 11).add(Duration(seconds: tick++)),
    );
  });

  tearDown(() async {
    await library.close();
    await temp.delete(recursive: true);
  });

  test('save creates with its creation time, then keeps it and sets updatedAt',
      () async {
    final first = await library.save(stageSet('a', title: 'Castle'));
    expect(first.createdAt, DateTime.utc(2020));
    expect(first.updatedAt.isAfter(DateTime.utc(2026)), isTrue);
    final again = await library.save(
        first.withChanges(title: 'Big castle', createdAt: DateTime.utc(2025)));
    expect(again.createdAt, DateTime.utc(2020));
    expect(again.updatedAt.isAfter(first.updatedAt), isTrue);
    final read = await library.stageSet(const StageSetId('a'));
    expect(read!.title, 'Big castle');
    expect(read.screens.single.id.value, 'sc1');
  });

  test('stage sets are listed newest first', () async {
    await library
        .save(stageSet('old').withChanges(createdAt: DateTime.utc(2021)));
    await library
        .save(stageSet('new').withChanges(createdAt: DateTime.utc(2024)));
    expect([for (final s in await library.stageSets()) s.id.value],
        ['new', 'old']);
  });

  test('tags are stored by save and replaced by setTags', () async {
    await library.save(stageSet('a', tags: ['knights', 'Oma']));
    await library.save(stageSet('b', tags: ['oma']));
    expect((await library.stageSet(const StageSetId('a')))!.tags,
        ['knights', 'Oma']);
    expect(await library.allTags(), [
      (tag: 'knights', count: 1),
      (tag: 'Oma', count: 2),
    ]);
    final updated = await library.setTags(const StageSetId('a'), [' x ']);
    expect(updated.tags, ['x']);
    expect((await library.stageSet(const StageSetId('a')))!.tags, ['x']);
    expect(
        () => library.setTags(const StageSetId('zz'), []), throwsArgumentError);
  });

  test('a flat matches only its recipe and its slot is replaced', () async {
    await library.save(stageSet('a'));
    const id = StageSetId('a'), screen = ScreenId('sc1');
    expect(await library.flatId(id, screen, FlatSlot.screen, 'r1'), isNull);
    final first =
        await library.storeFlat(id, screen, FlatSlot.screen, 'r1', jpeg([1]));
    expect(await library.flatId(id, screen, FlatSlot.screen, 'r1'), first);
    expect(await library.flatId(id, screen, FlatSlot.screen, 'r2'), isNull);
    expect(await library.flatId(id, screen, FlatSlot.tile(0), 'r1'), isNull);
    expect(await library.flatBytes(first!), jpeg([1]));
    final second =
        await library.storeFlat(id, screen, FlatSlot.screen, 'r2', jpeg([2]));
    expect(await library.flatBytes(first), isNull);
    expect(await library.flatBytes(second!), jpeg([2]));
    // An edit that keeps the recipe keeps the flat.
    final set = (await library.stageSet(id))!;
    await library.save(set.withChanges(title: 'Renamed', tags: ['t']));
    expect(await library.flatId(id, screen, FlatSlot.screen, 'r2'), second);
    expect(
        () => library.storeFlat(id, screen, FlatSlot.screen, 'r', Uint8List(4)),
        throwsArgumentError);
    expect(
        await library.storeFlat(
            const StageSetId('gone'), screen, FlatSlot.screen, 'r', jpeg([3])),
        isNull);
    // A screen saved away while its flat was painted: nothing stored, no file left.
    expect(
        await library.storeFlat(
            id, const ScreenId('goneScreen'), FlatSlot.screen, 'r', jpeg([4])),
        isNull);
    final files = Directory('${temp.path}/stories/flats').listSync();
    expect(files, hasLength(1));
  });

  test('a row whose screens cannot be read hides only itself', () async {
    final db = StoriesDatabase(NativeDatabase.memory());
    final own = DriftStageSetLibrary(db, () async => temp);
    addTearDown(own.close);
    await own.save(stageSet('a', title: 'Readable'));
    await own.save(stageSet('b'));
    // Written by a newer app version.
    await db.customStatement(
        "UPDATE stage_sets SET screens_version = 99 WHERE id = 'b'");
    expect([for (final s in await own.stageSets()) s.title], ['Readable']);
    expect(await own.stageSet(const StageSetId('b')), isNull);
  });

  test('showsFigure finds bases and placed figures, also in unreadable rows',
      () async {
    final db = StoriesDatabase(NativeDatabase.memory());
    final own = DriftStageSetLibrary(db, () async => temp);
    addTearDown(own.close);
    await own.save(stageSet('a', screens: [
      StageScreen(base: const PlateScreenBase(FigureRef('plate-a')), figures: [
        PlacedFigure(
            figure: const FigureRef('cat'),
            x: 0.5,
            y: 0.5,
            role: StageRole.actor,
            makesSounds: true),
      ]),
    ]));
    await own.save(stageSet('b', screens: [
      StageScreen(base: const PlateScreenBase(FigureRef('plate-b'))),
    ]));
    for (final id in ['plate-a', 'cat', 'plate-b']) {
      expect(await own.showsFigure(id), isTrue, reason: id);
    }
    expect(await own.showsFigure('dog'), isFalse);
    // Written by a newer app version: its plate still counts as shown.
    await db.customStatement(
        "UPDATE stage_sets SET screens_version = 99 WHERE id = 'b'");
    expect(await own.stageSet(const StageSetId('b')), isNull);
    expect(await own.showsFigure('plate-b'), isTrue);
    expect(await own.showsFigure('dog'), isFalse);
  });

  test('flats of screens that are gone are deleted on save', () async {
    await library.save(stageSet('a'));
    final flat = await library.storeFlat(const StageSetId('a'),
        const ScreenId('sc1'), FlatSlot.screen, 'r', jpeg([1]));
    await library.save(stageSet('a', screens: [
      StageScreen(id: const ScreenId('sc2'), base: const PaperScreenBase()),
    ]));
    expect(await library.flatBytes(flat!), isNull);
  });

  test('delete removes the stage set, its tags, flats and files', () async {
    await library.save(stageSet('a', tags: ['t']));
    final flat = await library.storeFlat(const StageSetId('a'),
        const ScreenId('sc1'), FlatSlot.screen, 'r', jpeg([1]));
    await library.delete(const StageSetId('a'));
    expect(await library.stageSet(const StageSetId('a')), isNull);
    expect(await library.flatBytes(flat!), isNull);
    expect(await library.allTags(), isEmpty);
    await library.delete(const StageSetId('a')); // unknown: ignored
  });

  test('changes emits after writes; deleteAll empties everything', () async {
    var count = 0;
    final sub = library.changes.listen((_) => count++);
    await library.save(stageSet('a'));
    await library.storeFlat(const StageSetId('a'), const ScreenId('sc1'),
        FlatSlot.screen, 'r', jpeg([1]));
    await library.deleteAll();
    await Future<void>.delayed(Duration.zero);
    expect(count, 3);
    expect(await library.stageSets(), isEmpty);
    await sub.cancel();
  });

  test('a stage set survives reading its placed figures back', () async {
    await library.save(stageSet('a', screens: [
      StageScreen(
          id: const ScreenId('sc1'),
          base: const PlateScreenBase(FigureRef('plate')),
          figures: [
            PlacedFigure(
                figure: const FigureRef('f'),
                x: 0.1,
                y: 0.9,
                role: StageRole.actor,
                makesSounds: true,
                name: 'Dragon'),
          ]),
    ]));
    final read = (await library.stageSet(const StageSetId('a')))!;
    final f = read.screens.single.figures.single;
    expect((f.figure.id, f.role, f.makesSounds, f.name),
        ('f', StageRole.actor, true, 'Dragon'));
  });

  test('flat slots', () {
    expect(FlatSlot.parse('tile-2'), FlatSlot.tile(2));
    expect(() => FlatSlot.tile(3), throwsArgumentError);
    expect(() => FlatSlot.parse('tile-9'), throwsArgumentError);
  });
}
