// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Variable, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

void main() {
  late Directory temp;
  late DrawingsDatabase db;
  late DriftDrawingLibrary library;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('handover_test');
    db = DrawingsDatabase(NativeDatabase.memory());
    library = DriftDrawingLibrary(
      db,
      DrawingFiles(() async => Directory('${temp.path}/drawings')),
      // Every drawing is 1600 × 900 (16:9: the stage fit is exact).
      inspect: (encoded) async =>
          (width: 1600, height: 900, thumbnail: Uint8List.fromList([7])),
    );
  });

  tearDown(() async {
    await library.close();
    await temp.delete(recursive: true);
  });

  FigureDraft draft(DefaultRole role, {String? name, bool? speaks}) =>
      FigureDraft(
        spritePng: Uint8List.fromList([1]),
        maskPng: Uint8List.fromList([1]),
        box: PixelBox(x: 700, y: 300, width: 200, height: 315),
        defaultRole: role,
        name: name,
        makesSounds: speaks,
        orientation: FigureOrientation.sideLeft,
      );

  /// A saved backdrop row as M2.5 wrote it (schema v7).
  Future<void> insertBackdrop(String id,
      {required Map<String, Object?> base,
      List<Map<String, Object?>> items = const [],
      String? name,
      String? flat,
      String? source,
      List<String> tags = const [],
      required String createdAt}) async {
    await db.customInsert(
      'INSERT INTO backdrops (id, name, base_json, items_json, flat_drawing_id, '
      'source_drawing_id, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      variables: [
        Variable<String>(id),
        Variable<String>(name),
        Variable<String>(jsonEncode(base)),
        Variable<String>(jsonEncode(items)),
        Variable<String>(flat),
        Variable<String>(source),
        Variable<String>(createdAt),
        Variable<String>(createdAt),
      ],
    );
    for (final tag in tags) {
      await db.customInsert(
          'INSERT INTO backdrop_tags (backdrop_id, tag) VALUES (?, ?)',
          variables: [Variable<String>(id), Variable<String>(tag)]);
    }
  }

  test('pending lists paper and drawing backdrops with default roles',
      () async {
    final drawing =
        await library.addDrawing(Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]));
    final [knight, ball, tree, house] = await library.saveFigures(drawing.id, [
      draft(DefaultRole.actor, name: 'Knight'),
      draft(DefaultRole.movable, name: 'Ball'),
      draft(DefaultRole.fixed, name: 'Tree'),
      draft(DefaultRole.fixed, name: 'House'),
    ]);
    // The paper backdrop first (older), with an item whose figure is gone.
    await insertBackdrop('paper',
        name: 'Sky',
        base: {
          'type': 'paper',
          'fill': {'type': 'gradient', 'topArgb': 1, 'bottomArgb': 2},
        },
        items: [
          {
            'id': 'i1',
            'figure': knight.id.value,
            'x': 0.3,
            'y': 0.9,
            'scale': 1.5,
            'facing': 'left',
          },
          {
            'id': 'i2',
            'figure': 'gone',
            'x': 0.3,
            'y': 0.9,
            'scale': 1.0,
            'facing': 'right',
          },
        ],
        tags: ['sky', 'blue'],
        createdAt: '2026-12-01T10:00:00.000Z');
    // The drawing backdrop keeps the ball explicitly and the house by its role default; the
    // knight (an actor) is removed by default and the tree explicitly.
    await insertBackdrop('drawing',
        base: {
          'type': 'drawing',
          'drawing': drawing.id.value,
          'choices': {
            ball.id.value: 'keep',
            tree.id.value: 'remove',
          },
        },
        source: drawing.id.value,
        createdAt: '2026-12-02T10:00:00.000Z');

    final [paper, fromDrawing] = await library.pending();
    expect((paper.id.value, paper.name), ('paper', 'Sky'));
    expect(paper.tags, ['blue', 'sky']);
    expect(paper.createdAt, DateTime.utc(2026, 12, 1, 10));
    expect(
        ((paper.base as LegacyPaper).fill as GradientLayoutFill).bottomArgb, 2);
    final [item] = paper.items;
    expect((item.id!.value, item.figure, item.x, item.scale, item.facing),
        ('i1', knight.id, 0.3, 1.5, StageFacing.left));
    expect((item.name, item.role, item.makesSounds),
        ('Knight', DefaultRole.actor, true));

    final base = fromDrawing.base as LegacyDrawing;
    expect(base.drawing, drawing.id);
    expect([for (final f in base.kept) f.figure], [ball.id, house.id]);
    final keptBall = base.kept.first;
    expect((keptBall.id, keptBall.role, keptBall.makesSounds, keptBall.name),
        (null, DefaultRole.movable, false, 'Ball'));
    expect(base.kept.last.role, DefaultRole.fixed);
    // Original place: a 16:9 drawing fills the stage, so the box maps directly.
    expect(keptBall.x, closeTo(800 / 1600, 1e-9));
    expect(keptBall.y, closeTo(615 / 900, 1e-9));
    expect(keptBall.scale, closeTo((315 / 900) / 0.35, 1e-9));
    expect(keptBall.facing, StageFacing.left);
    expect(fromDrawing.items, isEmpty);
  });

  test('finish deletes the row, its tags and its flat image', () async {
    await db.customInsert(
      'INSERT INTO drawings (id, width_px, height_px, origin, source_id, created_at) '
      "VALUES ('flat', 2048, 1152, 'backdrop_image', NULL, '2026-12-01T10:00:00.000Z')",
    );
    await insertBackdrop('b',
        base: {
          'type': 'paper',
          'fill': {'type': 'solid', 'argb': 5},
        },
        flat: 'flat',
        tags: ['x'],
        createdAt: '2026-12-01T10:00:00.000Z');
    await library.finish(const BackdropId('b'));
    expect(await library.pending(), isEmpty);
    expect(await library.drawing(const DrawingId('flat')), isNull);
    final tags = await db
        .customSelect('SELECT COUNT(*) AS n FROM backdrop_tags')
        .getSingle();
    expect(tags.read<int>('n'), 0);
    await library.finish(const BackdropId('b')); // unknown: ignored
  });
}
