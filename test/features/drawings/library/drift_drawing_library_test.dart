// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_images.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/data/row_codec.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';

/// A stand-in for the image codec: every "JPEG" is a 400 × 300 image.
Future<InspectedDrawing> fakeInspect(Uint8List encoded) async {
  if (encoded.isEmpty) throw ArgumentError('Not a readable image');
  return (width: 400, height: 300, thumbnail: Uint8List.fromList([7, 7]));
}

Uint8List bytes(List<int> values) => Uint8List.fromList(values);

/// Bytes that start like a JPEG file.
Uint8List jpeg(List<int> body) =>
    Uint8List.fromList([0xFF, 0xD8, 0xFF, ...body]);

void main() {
  late Directory temp;
  late Directory root;
  late DrawingsDatabase db;
  late DriftDrawingLibrary library;
  var tick = 0;

  DriftDrawingLibrary open(DrawingsDatabase db,
          {DrawingInspector inspect = fakeInspect}) =>
      DriftDrawingLibrary(
        db,
        DrawingFiles(() async => root),
        inspect: inspect,
        // One second per call, so creation order is unambiguous.
        clock: () => DateTime.utc(2026, 12, 8).add(Duration(seconds: tick++)),
      );

  // Some tests open a second database on purpose (reopening, the real codec).
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('drawings_test');
    root = Directory('${temp.path}/drawings');
    db = DrawingsDatabase(NativeDatabase.memory());
    library = open(db);
  });

  tearDown(() async {
    await library.close();
    await temp.delete(recursive: true);
  });

  FigureDraft draft({
    FigureId? id,
    DefaultRole defaultRole = DefaultRole.actor,
    String? name,
    int sprite = 1,
    PixelBox? box,
    FigureOrientation orientation = FigureOrientation.sideRight,
  }) =>
      FigureDraft(
        id: id,
        spritePng: bytes([sprite, sprite]),
        maskPng: bytes([sprite, 0]),
        box: box ?? PixelBox(x: 10, y: 20, width: 30, height: 40),
        defaultRole: defaultRole,
        name: name,
        orientation: orientation,
      );

  /// An M2.5 actor-free version of [source] with its files, as the library made them before
  /// plan default-roles (no longer added through the port).
  Future<DrawingId> legacyActorFree(DrawingId source, {int body = 9}) async {
    final id = DrawingId(newRandomId());
    await db.into(db.drawings).insert(drawingToRow(Drawing(
        id: id,
        createdAt: DateTime.utc(2026, 12, 1),
        widthPx: 400,
        heightPx: 300,
        origin: WithoutActors(source))));
    final files = DrawingFiles(() async => root);
    // Its thumbnail in the format of that time (PNG).
    for (final file in [
      await files.drawing(id),
      await files.legacyThumbnail(id)
    ]) {
      await file.create(recursive: true);
      await file.writeAsBytes(jpeg([body]));
    }
    return id;
  }

  Future<int> fileCount() async => await root.exists()
      ? await root.list(recursive: true).where((e) => e is File).length
      : 0;

  group('drawings', () {
    test('are added, listed newest first and read back', () async {
      final first = await library.addDrawing(jpeg([1, 2, 3]));
      final second = await library.addDrawing(jpeg([4, 5]));

      expect(first.widthPx, 400);
      expect(first.heightPx, 300);
      expect(first.origin, const Scanned());
      expect(first.id.value, matches(RegExp(r'^[0-9a-f]{32}$')));
      expect([for (final d in await library.drawings()) d.id],
          [second.id, first.id]);
      expect((await library.drawing(first.id))!.createdAt, first.createdAt);
      expect(await library.drawingBytes(first.id), jpeg([1, 2, 3]));
      expect(await library.thumbnailBytes(first.id), [7, 7]);
      expect(await library.drawing(const DrawingId('nope')), isNull);
    });

    test('are files next to the database', () async {
      final drawing = await library.addDrawing(jpeg([1]));
      expect(File('${root.path}/drawings/${drawing.id.value}.jpg').existsSync(),
          isTrue);
      expect(File('${root.path}/thumbs/${drawing.id.value}.jpg').existsSync(),
          isTrue);
      expect(await fileCount(), 2, reason: 'no temporary files left');
    });

    test('M2.5 actor-free drawings still read with their source', () async {
      final source = await library.addDrawing(jpeg([1]));
      final derived = await legacyActorFree(source.id);
      expect(
          (await library.drawing(derived))!.origin, WithoutActors(source.id));
    });

    test('need readable bytes and are never actor-free versions', () async {
      final source = await library.addDrawing(jpeg([1]));
      await expectLater(
          library.addDrawing(jpeg([2]), origin: WithoutActors(source.id)),
          throwsArgumentError,
          reason: 'background plates replaced actor-free drawings');
      await library.deleteDrawing(source.id);
      await expectLater(library.addDrawing(bytes([])), throwsArgumentError);
      await expectLater(library.addDrawing(bytes([0x89, 0x50, 0x4E, 0x47])),
          throwsArgumentError,
          reason: 'only JPEG is stored as a drawing');
      expect(await library.drawings(), isEmpty);
      expect(await fileCount(), 0);
    });

    test('with a missing file read as null bytes', () async {
      final drawing = await library.addDrawing(jpeg([1]));
      await File('${root.path}/drawings/${drawing.id.value}.jpg').delete();
      expect(await library.drawingBytes(drawing.id), isNull);
      expect(await library.thumbnailBytes(drawing.id), [7, 7]);
      expect(await library.drawingBytes(const DrawingId('nope')), isNull);
    });
  });

  group('figures', () {
    late Drawing drawing;
    setUp(() async => drawing = await library.addDrawing(jpeg([1])));

    test('are saved with their files and read back in order', () async {
      final saved = await library.saveFigures(drawing.id, [
        draft(name: ' Fox ', sprite: 1),
        draft(defaultRole: DefaultRole.fixed, name: 'Tree', sprite: 2),
      ]);

      expect(saved, hasLength(2));
      final figures = await library.figures();
      expect([for (final f in figures) f.name], ['Fox', 'Tree']);
      expect(figures.first.makesSounds, isTrue);
      expect(figures.first.drawing, drawing.id);
      expect(figures.first.box, PixelBox(x: 10, y: 20, width: 30, height: 40));
      expect(await library.spriteBytes(saved[1].id), [2, 2]);
      expect(await library.maskBytes(saved[1].id), [2, 0]);
      expect((await library.figure(saved[0].id))!.name, 'Fox');
    });

    test('are filtered by drawing', () async {
      final other = await library.addDrawing(jpeg([2]));
      await library.saveFigures(drawing.id, [
        draft(name: 'Fox'),
        draft(defaultRole: DefaultRole.movable, name: 'Ball')
      ]);
      await library.saveFigures(
          other.id, [draft(defaultRole: DefaultRole.movable, name: 'Kite')]);

      Future<List<String?>> names({DrawingId? drawing}) async =>
          [for (final f in await library.figures(drawing: drawing)) f.name];
      expect(await names(drawing: drawing.id), ['Fox', 'Ball']);
      expect(await names(), ['Fox', 'Ball', 'Kite']);
    });

    test('keep their default role and "makes sounds" as saved', () async {
      final saved = await library.saveFigures(drawing.id, [
        draft(name: 'Fox'),
        FigureDraft(
            spritePng: bytes([2, 2]),
            maskPng: bytes([2, 0]),
            box: PixelBox(x: 1, y: 1, width: 5, height: 5),
            defaultRole: DefaultRole.fixed,
            makesSounds: true,
            name: 'Talking tree'),
        FigureDraft(
            spritePng: bytes([3, 3]),
            maskPng: bytes([3, 0]),
            box: PixelBox(x: 1, y: 1, width: 5, height: 5),
            defaultRole: DefaultRole.actor,
            makesSounds: false,
            name: 'Mute fox'),
      ]);
      expect([
        for (final f in await library.figures()) (f.defaultRole, f.makesSounds)
      ], [
        (DefaultRole.actor, true),
        (DefaultRole.fixed, true),
        (DefaultRole.actor, false),
      ]);
      expect([for (final f in saved) f.makesSounds], [true, true, false]);
    });

    test('an unknown stored default role reads as actor', () async {
      final [fox] = await library.saveFigures(drawing.id, [draft(name: 'Fox')]);
      await library.updateFigure(fox.id, defaultRole: DefaultRole.fixed);
      await db.customStatement(
          "UPDATE figures SET default_role = 'sidekick' WHERE id = ?",
          [fox.id.value]);
      expect((await library.figure(fox.id))!.defaultRole, DefaultRole.actor);
      expect(await library.figures(), hasLength(1));
    });

    test('saving again replaces them and keeps the ids of kept figures',
        () async {
      final first = await library.saveFigures(drawing.id, [
        draft(name: 'Fox', sprite: 1),
        draft(name: 'Owl', sprite: 2),
      ]);
      final fox = first[0];
      final owl = first[1];

      final second = await library.saveFigures(drawing.id, [
        draft(name: 'Hedgehog', sprite: 3),
        draft(id: fox.id, name: 'Fred', sprite: 4),
      ]);

      expect(second[1].id, fox.id);
      expect(second[1].createdAt, fox.createdAt);
      expect(second[0].id, isNot(anyOf(fox.id, owl.id)));
      expect([for (final f in await library.figures()) f.name],
          ['Hedgehog', 'Fred']);
      expect(await library.figure(owl.id), isNull);
      expect(await library.spriteBytes(fox.id), [4, 4]);
      expect(await library.spriteBytes(owl.id), isNull);
      expect(await fileCount(), 2 + 4, reason: 'the owl files are deleted');
    });

    test(
        'the save order: a review save moves the drawing\'s cut-outs to the end '
        'in the drafts\' order; an added figure and a field write keep the rest '
        '(schema 13, review E3)', () async {
      final other = await library.addDrawing(jpeg([2]));
      final [fox, owl] = await library.saveFigures(
          drawing.id, [draft(name: 'Fox'), draft(name: 'Owl', sprite: 2)]);
      final [kite] =
          await library.saveFigures(other.id, [draft(name: 'Kite', sprite: 3)]);
      Future<List<String?>> names({DrawingId? drawing}) async =>
          [for (final f in await library.figures(drawing: drawing)) f.name];
      expect(await names(), ['Fox', 'Owl', 'Kite']);

      // Reordered, one new in between: as a delete and re-insert would order them.
      await library.saveFigures(drawing.id, [
        draft(id: owl.id, name: 'Owl', sprite: 2),
        draft(name: 'Bee', sprite: 4),
        draft(id: fox.id, name: 'Fox'),
      ]);
      expect(await names(), ['Kite', 'Owl', 'Bee', 'Fox']);
      expect(await names(drawing: drawing.id), ['Owl', 'Bee', 'Fox']);

      await library.updateFigure(kite.id, name: 'Kite 2');
      final [ant] =
          await library.addFigures(other.id, [draft(name: 'Ant', sprite: 5)]);
      expect(await names(), ['Kite 2', 'Owl', 'Bee', 'Fox', 'Ant']);
      expect(ant.drawing, other.id);
      expect([for (final e in await library.figureEntries()) e.figure.name],
          ['Kite 2', 'Owl', 'Bee', 'Fox', 'Ant']);
    });

    test('a failed save leaves the files of kept figures as they were',
        () async {
      final [fox] = await library.saveFigures(drawing.id, [draft(sprite: 1)]);

      await expectLater(
          library.saveFigures(drawing.id, [
            draft(id: fox.id, sprite: 2),
            draft(box: PixelBox(x: 0, y: 0, width: 401, height: 1)),
          ]),
          throwsArgumentError);

      expect(await library.spriteBytes(fox.id), [1, 1]);
      expect(await library.maskBytes(fox.id), [1, 0]);
      expect(await library.hasMask(fox.id), isTrue);
      expect(await fileCount(), 2 + 2, reason: 'no staged files left');
    });

    test('need boxes inside the drawing and ids of this drawing', () async {
      final other = await library.addDrawing(jpeg([2]));
      final [foreign] = await library.saveFigures(other.id, [draft()]);
      final [own] = await library.saveFigures(drawing.id, [draft()]);

      await expectLater(
          library.saveFigures(drawing.id,
              [draft(box: PixelBox(x: 390, y: 0, width: 11, height: 10))]),
          throwsArgumentError);
      await expectLater(
          library.saveFigures(drawing.id, [draft(id: foreign.id)]),
          throwsArgumentError);
      await expectLater(
          library
              .saveFigures(drawing.id, [draft(id: own.id), draft(id: own.id)]),
          throwsArgumentError);
      await expectLater(library.saveFigures(const DrawingId('nope'), [draft()]),
          throwsArgumentError);
      expect([for (final f in await library.figures()) f.id],
          [foreign.id, own.id]);
    });

    test('are updated by the domain rules', () async {
      final [fox] = await library.saveFigures(drawing.id, [draft(name: 'Fox')]);

      final prop = await library.updateFigure(fox.id,
          defaultRole: DefaultRole.movable,
          orientation: FigureOrientation.top(225));
      expect(prop.makesSounds, isFalse);
      expect(prop.orientation, FigureOrientation.top(225));
      expect(prop.name, 'Fox');

      final renamed = await library.updateFigure(fox.id, name: '  ');
      expect(renamed.name, isNull);

      final sounding = await library.updateFigure(fox.id, makesSounds: true);
      expect((sounding.defaultRole, sounding.makesSounds),
          (DefaultRole.movable, true));
      await library.updateFigure(fox.id, makesSounds: false);

      final stored = (await library.figure(fox.id))!;
      expect(stored.defaultRole, DefaultRole.movable);
      expect(stored.makesSounds, isFalse);
      expect(stored.name, isNull);
      expect(stored.orientation, FigureOrientation.top(225));

      await expectLater(library.updateFigure(const FigureId('nope'), name: 'x'),
          throwsArgumentError);
    });
  });

  group('deleting', () {
    test('a drawing deletes its figures and derived drawings', () async {
      final source = await library.addDrawing(jpeg([1]));
      // Saved before the derived drawing exists: saving figures deletes it.
      final [tree] = await library
          .saveFigures(source.id, [draft(defaultRole: DefaultRole.fixed)]);
      final derived = await legacyActorFree(source.id);
      final other = await library.addDrawing(jpeg([3]));
      final [bush] = await library
          .saveFigures(derived, [draft(defaultRole: DefaultRole.fixed)]);
      final [house] = await library
          .saveFigures(other.id, [draft(defaultRole: DefaultRole.fixed)]);
      await library.deleteDrawing(source.id);

      expect([for (final d in await library.drawings()) d.id], [other.id]);
      expect([for (final f in await library.figures()) f.id], [house.id]);
      expect(await library.drawingBytes(derived), isNull);
      expect(await library.spriteBytes(tree.id), isNull);
      expect(await library.maskBytes(bush.id), isNull);
      expect(await library.hasMask(bush.id), isFalse);
      expect(await fileCount(), 2 + 2,
          reason: 'only the other drawing is left');

      await library.deleteDrawing(const DrawingId('nope'));
    });

    test('M2.5 actor-free drawings go with their files, once, the rest stays',
        () async {
      final source = await library.addDrawing(jpeg([1]));
      final [fox] = await library.saveFigures(source.id, [draft()]);
      final first = await legacyActorFree(source.id);
      final second = await legacyActorFree(source.id, body: 8);
      expect(await fileCount(), 2 + 2 + 2 + 2);
      var changes = 0;
      final subscription = library.changes.listen((_) => changes++);
      addTearDown(subscription.cancel);

      expect(await library.removeActorFreeDrawings(), 2);
      expect(await library.removeActorFreeDrawings(), 0, reason: 'idempotent');
      await pumpEventQueue();

      expect([for (final d in await library.drawings()) d.id], [source.id]);
      expect(await library.drawing(first), isNull);
      expect(await library.drawingBytes(second), isNull);
      expect([for (final f in await library.figures()) f.id], [fox.id]);
      expect(await fileCount(), 2 + 2, reason: 'the source and its figure');
      expect(changes, 1);
    });

    test('everything empties the database and the folder', () async {
      final drawing = await library.addDrawing(jpeg([1]));
      await library
          .saveFigures(drawing.id, [draft(defaultRole: DefaultRole.fixed)]);

      await library.deleteAll();

      expect(await library.drawings(), isEmpty);
      expect(await library.figures(), isEmpty);
      expect(await fileCount(), 0);

      // The library keeps working afterwards.
      await library.addDrawing(jpeg([2]));
      expect(await library.drawings(), hasLength(1));
    });
  });

  group('tags', () {
    late Drawing drawing;
    late Figure fox, tree;

    setUp(() async {
      drawing = await library.addDrawing(jpeg([1]));
      [fox, tree] = await library.saveFigures(drawing.id, [
        draft(name: 'Fox'),
        draft(defaultRole: DefaultRole.fixed, name: 'Tree'),
      ]);
    });

    test('are set, normalized, read back sorted and counted', () async {
      final tagged = await library.setFigureTags(
          fox.id, ['  knights ', 'Oma\'s   visit', 'Knights', '']);
      expect(tagged.tags, ['knights', "Oma's visit"]);
      expect((await library.figure(fox.id))!.tags, ['knights', "Oma's visit"]);
      expect((await library.figures()).first.tags, ['knights', "Oma's visit"]);
      expect((await library.figures(drawing: drawing.id)).last.tags, isEmpty);
      await library.setFigureTags(tree.id, ['Forest', 'KNIGHTS']);

      // Figure tags only (stage sets count their own, in stories).
      expect(await library.allTags(), [
        (tag: 'Forest', count: 1),
        (tag: 'KNIGHTS', count: 2),
        (tag: "Oma's visit", count: 1),
      ]);

      // Replacing drops the old ones.
      await library.setFigureTags(fox.id, const []);
      expect((await library.figure(fox.id))!.tags, isEmpty);
    });

    test('stay when a figure is updated or saved again', () async {
      await library.setFigureTags(fox.id, ['knights']);
      await library.updateFigure(fox.id, name: 'Foxy');
      expect((await library.figure(fox.id))!.tags, ['knights']);
      final [kept] = await library
          .saveFigures(drawing.id, [draft(id: fox.id, name: 'Foxy')]);
      expect(kept.tags, ['knights']);
      expect((await library.figure(fox.id))!.tags, ['knights']);
    });

    test('go with their item', () async {
      await library.setFigureTags(fox.id, ['knights']);
      await library.setFigureTags(tree.id, ['forest']);
      await library.deleteFigure(fox.id);
      expect(await library.allTags(), [(tag: 'forest', count: 1)]);
      await library.deleteDrawing(drawing.id);
      expect(await library.allTags(), isEmpty);
    });

    test('need a known item', () async {
      expect(() => library.setFigureTags(const FigureId('nope'), ['a']),
          throwsArgumentError);
    });

    test('a write emits on changes', () async {
      var count = 0;
      final subscription = library.changes.listen((_) => count++);
      addTearDown(subscription.cancel);
      await library.setFigureTags(fox.id, ['a']);
      await library.setFigureTags(tree.id, ['b']);
      await library.allTags(); // reads don't emit
      await pumpEventQueue();
      expect(count, 2);
    });
  });

  test('changes emits after every write', () async {
    var count = 0;
    final subscription = library.changes.listen((_) => count++);
    addTearDown(subscription.cancel);

    final drawing = await library.addDrawing(jpeg([1]));
    final [tree] = await library
        .saveFigures(drawing.id, [draft(defaultRole: DefaultRole.fixed)]);
    await library.updateFigure(tree.id, name: 'Tree');
    await library.setFigureTags(tree.id, ['t']);
    await library.deleteDrawing(drawing.id);
    await library.deleteAll();
    await library.drawings(); // reads don't emit
    await pumpEventQueue();

    expect(count, 6);
  });

  test('a file database keeps its data when reopened', () async {
    final file = File('${temp.path}/drawings.sqlite');
    var reopened = open(DrawingsDatabase(NativeDatabase(file)));
    final drawing = await reopened.addDrawing(jpeg([1]));
    final [fox] = await reopened.saveFigures(drawing.id, [draft(name: 'Fox')]);
    await reopened.close();

    reopened = open(DrawingsDatabase(NativeDatabase(file)));
    addTearDown(reopened.close);
    expect([for (final d in await reopened.drawings()) d.id], [drawing.id]);
    expect((await reopened.figure(fox.id))!.name, 'Fox');
    expect(await reopened.spriteBytes(fox.id), [1, 1]);
  });

  test(
      'a review save writes the orientation of a kept, a merged and a new figure, '
      'and they read back after reopening (in-place save, review E3)',
      () async {
    final file = File('${temp.path}/drawings.sqlite');
    var reopened = open(DrawingsDatabase(NativeDatabase(file)));
    final drawing = await reopened.addDrawing(jpeg([1]));
    final [fox, left, right] = await reopened.saveFigures(drawing.id, [
      draft(name: 'Fox'),
      draft(name: 'Left half', sprite: 2),
      draft(name: 'Right half', sprite: 3),
    ]);

    // The fox is kept and turned; the halves are merged into a new figure that looks left
    // (the review keeps neither half's id); a new owl faces front.
    final [keptFox, pair, owl] = await reopened.saveFigures(drawing.id, [
      draft(id: fox.id, name: 'Fox', orientation: FigureOrientation.sideLeft),
      draft(name: 'Pair', sprite: 4, orientation: FigureOrientation.sideLeft),
      draft(name: 'Owl', sprite: 5, orientation: FigureOrientation.front),
    ]);
    expect(keptFox.id, fox.id);
    expect(keptFox.orientation, FigureOrientation.sideLeft);
    expect(pair.orientation, FigureOrientation.sideLeft);
    await reopened.close();

    reopened = open(DrawingsDatabase(NativeDatabase(file)));
    addTearDown(reopened.close);
    final saved = {
      for (final f in await reopened.figures(drawing: drawing.id)) f.name: f,
    };
    expect(saved.keys, unorderedEquals(['Fox', 'Pair', 'Owl']));
    expect(saved['Fox']!.id, fox.id);
    expect(saved['Fox']!.orientation, FigureOrientation.sideLeft);
    expect(saved['Pair']!.orientation, FigureOrientation.sideLeft);
    expect(saved['Owl']!.orientation, FigureOrientation.front);
    expect(await reopened.figure(left.id), isNull);
    expect(await reopened.figure(right.id), isNull);
    expect(owl.orientation, FigureOrientation.front);
  });

  test('the real codec reads the size and makes a 512 px JPEG thumbnail',
      () async {
    final real = open(DrawingsDatabase(NativeDatabase.memory()),
        inspect: inspectDrawing);
    addTearDown(real.close);
    final owl =
        await File(
            'test/fixtures/drawings/photos/painted-elephant-with-balloons.jpg')
            .readAsBytes();

    final drawing = await real.addDrawing(owl);

    final inspected = await inspectDrawing(owl);
    expect(drawing.widthPx, inspected.width);
    expect(drawing.heightPx, inspected.height);
    final thumbnailBytes = (await real.thumbnailBytes(drawing.id))!;
    expect(thumbnailBytes.take(3), [0xFF, 0xD8, 0xFF]);
    expect(await File('${root.path}/thumbs/${drawing.id.value}.jpg').exists(),
        isTrue);
    expect(thumbnailBytes.length, lessThan(owl.length));
    final thumbnail = await inspectDrawing(thumbnailBytes);
    expect(
        thumbnail.width > thumbnail.height ? thumbnail.width : thumbnail.height,
        512);
    expect(thumbnail.width / thumbnail.height,
        closeTo(drawing.widthPx / drawing.heightPx, 0.01));
    await expectLater(real.addDrawing(jpeg([1, 2, 3])), throwsArgumentError);
    final cutOff = Uint8List.sublistView(owl, 0, owl.length ~/ 3);
    await expectLater(real.addDrawing(cutOff), throwsArgumentError);
    expect(await real.drawings(), hasLength(1));
  });

  test('the provider can be overridden in tests', () async {
    final container = ProviderContainer(
        overrides: [drawingLibraryProvider.overrideWithValue(library)]);
    addTearDown(container.dispose);
    expect(container.read(drawingLibraryProvider), same(library));
  });
}
