// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/data/drawing_images.dart';
import 'package:kritzel_theater/features/drawings/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

/// A stand-in for the image codec: every "JPEG" is a 400 × 300 image.
Future<InspectedDrawing> fakeInspect(Uint8List encoded) async {
  if (encoded.isEmpty) throw ArgumentError('Not a readable image');
  return (width: 400, height: 300, thumbnailPng: Uint8List.fromList([7, 7]));
}

Uint8List bytes(List<int> values) => Uint8List.fromList(values);

/// Bytes that start like a JPEG file.
Uint8List jpeg(List<int> body) =>
    Uint8List.fromList([0xFF, 0xD8, 0xFF, ...body]);

void main() {
  late Directory temp;
  late Directory root;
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
    library = open(DrawingsDatabase(NativeDatabase.memory()));
  });

  tearDown(() async {
    await library.close();
    await temp.delete(recursive: true);
  });

  FigureDraft draft({
    FigureId? id,
    SuggestedRole role = SuggestedRole.actor,
    String? name,
    int sprite = 1,
    PixelBox? box,
  }) =>
      FigureDraft(
        id: id,
        spritePng: bytes([sprite, sprite]),
        maskPng: bytes([sprite, 0]),
        box: box ?? PixelBox(x: 10, y: 20, width: 30, height: 40),
        role: role,
        name: name,
      );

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
      expect(File('${root.path}/thumbs/${drawing.id.value}.png').existsSync(),
          isTrue);
      expect(await fileCount(), 2, reason: 'no temporary files left');
    });

    test('derived without actors refer to their source', () async {
      final source = await library.addDrawing(jpeg([1]));
      final derived =
          await library.addDrawing(jpeg([2]), origin: WithoutActors(source.id));
      expect((await library.drawing(derived.id))!.origin,
          WithoutActors(source.id));
    });

    test('need a known source and readable bytes', () async {
      await expectLater(
          library.addDrawing(jpeg([1]),
              origin: const WithoutActors(DrawingId('nope'))),
          throwsArgumentError);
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
        draft(role: SuggestedRole.scenery, name: 'Tree', sprite: 2),
      ]);

      expect(saved, hasLength(2));
      final figures = await library.figures();
      expect([for (final f in figures) f.name], ['Fox', 'Tree']);
      expect(figures.first.speaks, isTrue);
      expect(figures.first.drawing, drawing.id);
      expect(figures.first.box, PixelBox(x: 10, y: 20, width: 30, height: 40));
      expect(await library.spriteBytes(saved[1].id), [2, 2]);
      expect(await library.maskBytes(saved[1].id), [2, 0]);
      expect((await library.figure(saved[0].id))!.name, 'Fox');
    });

    test('are filtered by drawing and role', () async {
      final other = await library.addDrawing(jpeg([2]));
      await library.saveFigures(drawing.id,
          [draft(name: 'Fox'), draft(role: SuggestedRole.prop, name: 'Ball')]);
      await library.saveFigures(
          other.id, [draft(role: SuggestedRole.prop, name: 'Kite')]);

      Future<List<String?>> names(
              {DrawingId? drawing, SuggestedRole? role}) async =>
          [
            for (final f in await library.figures(drawing: drawing, role: role))
              f.name
          ];
      expect(await names(drawing: drawing.id), ['Fox', 'Ball']);
      expect(await names(role: SuggestedRole.prop), ['Ball', 'Kite']);
      expect(
          await names(drawing: other.id, role: SuggestedRole.actor), isEmpty);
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
          role: SuggestedRole.prop, orientation: FigureOrientation.top(225));
      expect(prop.speaks, isFalse);
      expect(prop.orientation, FigureOrientation.top(225));
      expect(prop.name, 'Fox');

      final renamed = await library.updateFigure(fox.id, name: '  ');
      expect(renamed.name, isNull);

      final stored = (await library.figure(fox.id))!;
      expect(stored.role, SuggestedRole.prop);
      expect(stored.speaks, isFalse);
      expect(stored.name, isNull);
      expect(stored.orientation, FigureOrientation.top(225));

      await expectLater(library.updateFigure(const FigureId('nope'), name: 'x'),
          throwsArgumentError);
    });
  });

  group('saved backdrops', () {
    late Figure tree;
    late Figure ball;
    late Figure fox;
    late Drawing drawing;

    setUp(() async {
      drawing = await library.addDrawing(jpeg([1]));
      [tree, ball, fox] = await library.saveFigures(drawing.id, [
        draft(role: SuggestedRole.scenery, name: 'Tree'),
        draft(role: SuggestedRole.prop, name: 'Ball'),
        draft(name: 'Fox'),
      ]);
    });

    LayoutItem at(Figure figure, {double x = 0.5}) =>
        LayoutItem(figure: figure.id, x: x, y: 0.9, scale: 1.5);

    test('are saved, listed newest first and replaced by id', () async {
      final forest = await library.saveBackdrop(
        name: 'Forest',
        base: const PaperBase(
            GradientLayoutFill(topArgb: 0xFF87CEEB, bottomArgb: 0xFF228B22)),
        items: [at(tree, x: 0.2), at(ball)],
      );
      final empty = await library.saveBackdrop(
          base: const PaperBase(SolidLayoutFill(0xFFFFF8E7)), items: const []);

      expect([for (final l in await library.backdrops()) l.id],
          [empty.id, forest.id]);
      final stored = (await library.backdrop(forest.id))!;
      expect(stored.name, 'Forest');
      expect(
          stored.base,
          const PaperBase(
              GradientLayoutFill(topArgb: 0xFF87CEEB, bottomArgb: 0xFF228B22)));
      expect([
        for (final i in stored.items) (i.figure, i.x, i.y, i.scale)
      ], [
        (tree.id, 0.2, 0.9, 1.5),
        (ball.id, 0.5, 0.9, 1.5),
      ]);

      final replaced = await library.saveBackdrop(
          id: forest.id,
          name: 'Dark forest',
          base: const PaperBase(SolidLayoutFill(0xFF000000)),
          items: [at(tree)]);
      expect(replaced.createdAt, forest.createdAt);
      final reread = (await library.backdrop(forest.id))!;
      expect(reread.name, 'Dark forest');
      expect(reread.base, const PaperBase(SolidLayoutFill(0xFF000000)));
      expect(reread.items, hasLength(1));
      expect(await library.backdrops(), hasLength(2));

      await library.deleteBackdrop(empty.id);
      expect([for (final l in await library.backdrops()) l.id], [forest.id]);
    });

    test('take any existing figure, a suggested actor too (ADR-0011)',
        () async {
      final layout = await library.saveBackdrop(
          base: const PaperBase(SolidLayoutFill(0)),
          items: [at(tree), at(fox)]);
      expect([
        for (final i in (await library.backdrop(layout.id))!.items) i.figure
      ], [
        tree.id,
        fox.id
      ]);
      await expectLater(
          library.saveBackdrop(
              base: const PaperBase(SolidLayoutFill(0)),
              items: [
                LayoutItem(figure: const FigureId('nope'), x: 0.5, y: 0.5)
              ]),
          throwsArgumentError);
      expect(await library.backdrops(), hasLength(1));
    });

    test('keep their items when a role changes; lose deleted figures',
        () async {
      final layout = await library.saveBackdrop(
          base: const PaperBase(SolidLayoutFill(0)),
          items: [at(tree), at(ball), at(fox), at(tree)]);

      await library.updateFigure(ball.id, role: SuggestedRole.actor);
      await library.updateFigure(fox.id, role: SuggestedRole.scenery);
      expect([
        for (final i in (await library.backdrop(layout.id))!.items) i.figure
      ], [
        tree.id,
        ball.id,
        fox.id,
        tree.id
      ]);

      // A re-save that changes roles keeps the items; figures left out are removed.
      await library.saveFigures(drawing.id, [
        draft(id: tree.id, role: SuggestedRole.actor),
        draft(id: ball.id, role: SuggestedRole.prop),
      ]);
      expect([
        for (final i in (await library.backdrop(layout.id))!.items) i.figure
      ], [
        tree.id,
        ball.id,
        tree.id
      ]);

      await library.deleteFigure(tree.id);
      expect([
        for (final i in (await library.backdrop(layout.id))!.items) i.figure
      ], [
        ball.id
      ]);
    });

    test('keep item ids across edits; a new or copied backdrop gets new ids',
        () async {
      final first = await library.saveBackdrop(
          base: const PaperBase(SolidLayoutFill(0)),
          items: [at(tree), at(ball)]);
      final ids = [for (final i in first.items) i.id];
      expect(ids.toSet(), hasLength(2));

      final moved = await library.saveBackdrop(
          id: first.id,
          base: first.base,
          items: [first.items[1].withChanges(x: 0.1), first.items[0]]);
      expect([for (final i in moved.items) i.id], [ids[1], ids[0]]);
      expect([for (final i in (await library.backdrop(first.id))!.items) i.id],
          [ids[1], ids[0]]);
      expect(moved.updatedAt.isAfter(first.updatedAt), isTrue);

      final copy =
          await library.saveBackdrop(base: moved.base, items: moved.items);
      expect(copy.id, isNot(first.id));
      expect([for (final i in copy.items) i.figure], [ball.id, tree.id]);
      expect({for (final i in copy.items) i.id}.intersection(ids.toSet()),
          isEmpty);

      await expectLater(
          library.saveBackdrop(
              id: const BackdropId('nope'),
              base: const PaperBase(SolidLayoutFill(0)),
              items: const []),
          throwsArgumentError);
    });

    test('a drawing base keeps its choices; only its own figures', () async {
      final other = await library.addDrawing(jpeg([2]));
      final [house] = await library
          .saveFigures(other.id, [draft(role: SuggestedRole.scenery)]);
      final room = await library.saveBackdrop(
          name: 'Room',
          base: DrawingBase(drawing.id, {
            tree.id: BaseFigureChoice.remove,
            fox.id: BaseFigureChoice.keep,
          }),
          items: [at(house)]);
      final stored = (await library.backdrop(room.id))!;
      final base = stored.base as DrawingBase;
      expect(base.drawing, drawing.id);
      expect(base.choices,
          {tree.id: BaseFigureChoice.remove, fox.id: BaseFigureChoice.keep});
      // Without an entry: suggested actors and props go, scenery stays.
      expect(base.choiceFor(ball), BaseFigureChoice.remove);
      expect(base.removed([tree, ball, fox]), [tree, ball]);

      await expectLater(
          library.saveBackdrop(
              base: DrawingBase(drawing.id, {house.id: BaseFigureChoice.keep}),
              items: const []),
          throwsArgumentError);
      await expectLater(
          library.saveBackdrop(
              base: DrawingBase(const DrawingId('nope')), items: const []),
          throwsArgumentError);
    });

    test('a deleted base figure loses its choice; the recipe saves again',
        () async {
      final room = await library.saveBackdrop(
          base: DrawingBase(drawing.id, {
            tree.id: BaseFigureChoice.keep,
            fox.id: BaseFigureChoice.keep,
          }),
          items: const []);
      await library.deleteFigure(tree.id);
      expect(
          (await library.backdrop(room.id))!.base,
          isA<DrawingBase>().having(
              (b) => b.choices, 'choices', {fox.id: BaseFigureChoice.keep}));
      // The editor may still hold the old choices: the deleted figure's is dropped.
      final saved = await library
          .saveBackdrop(id: room.id, base: room.base, items: const []);
      expect(
          (saved.base as DrawingBase).choices, {fox.id: BaseFigureChoice.keep});
    });

    test('store a flat image for the current recipe only', () async {
      final backdrop = await library.saveBackdrop(
          base: const PaperBase(SolidLayoutFill(0)), items: [at(tree)]);
      final flat = (await library.storeFlatImage(backdrop.id, jpeg([9]),
          recipeOf: backdrop.updatedAt))!;
      expect(flat.origin, BackdropImage(backdrop.id));
      expect(
          (await library.drawing(flat.id))!.origin, BackdropImage(backdrop.id));
      expect((await library.backdrop(backdrop.id))!.flat, flat.id);
      expect(await library.drawingBytes(flat.id), jpeg([9]));

      // A rename keeps the flat image; an edit deletes it.
      final renamed = await library.renameBackdrop(backdrop.id, 'Woods');
      expect(renamed.flat, flat.id);
      expect((await library.backdrop(backdrop.id))!.name, 'Woods');
      final edited = await library.saveBackdrop(
          id: backdrop.id, base: backdrop.base, items: [at(ball)]);
      expect(edited.flat, isNull);
      expect(await library.drawing(flat.id), isNull);
      expect(await library.drawingBytes(flat.id), isNull);

      // Rendered for the old recipe: dropped.
      expect(
          await library.storeFlatImage(backdrop.id, jpeg([8]),
              recipeOf: backdrop.updatedAt),
          isNull);
      expect((await library.backdrop(backdrop.id))!.flat, isNull);
      await expectLater(
          library.addDrawing(jpeg([7]), origin: BackdropImage(backdrop.id)),
          throwsArgumentError);
    });

    test('deleting a figure drops its items without re-rendering', () async {
      final backdrop = await library.saveBackdrop(
          base: const PaperBase(SolidLayoutFill(0)),
          items: [at(tree), at(ball)]);
      final flat = await library.storeFlatImage(backdrop.id, jpeg([9]),
          recipeOf: backdrop.updatedAt);
      await library.deleteFigure(tree.id);
      final stored = (await library.backdrop(backdrop.id))!;
      expect([for (final i in stored.items) i.figure], [ball.id]);
      expect(stored.items.single.id, backdrop.items[1].id);
      expect(stored.flat, flat!.id);
      expect(stored.updatedAt, backdrop.updatedAt);
    });

    test('deleting a backdrop deletes its flat image', () async {
      final backdrop = await library.saveBackdrop(
          base: const PaperBase(SolidLayoutFill(0)), items: [at(tree)]);
      final flat = await library.storeFlatImage(backdrop.id, jpeg([9]),
          recipeOf: backdrop.updatedAt);
      final files = await fileCount();
      await library.deleteBackdrop(backdrop.id);
      expect(await library.backdrops(), isEmpty);
      expect(await library.drawing(flat!.id), isNull);
      expect(await fileCount(), files - 2);
      await library.deleteBackdrop(backdrop.id);
    });

    test('deleting the base drawing deletes the backdrops on it', () async {
      final other = await library.addDrawing(jpeg([2]));
      final [house] = await library
          .saveFigures(other.id, [draft(role: SuggestedRole.scenery)]);
      final room = await library
          .saveBackdrop(base: DrawingBase(drawing.id), items: [at(house)]);
      final paper = await library.saveBackdrop(
          base: const PaperBase(SolidLayoutFill(0)), items: [at(house)]);
      final flat = await library.storeFlatImage(room.id, jpeg([9]),
          recipeOf: room.updatedAt);

      await library.deleteDrawing(drawing.id);

      expect([for (final b in await library.backdrops()) b.id], [paper.id]);
      expect(await library.drawing(flat!.id), isNull);
      expect(await library.drawingBytes(flat.id), isNull);
    });
  });

  group('deleting', () {
    test('a drawing deletes its figures, derived drawings and backdrop items',
        () async {
      final source = await library.addDrawing(jpeg([1]));
      // Saved before the derived drawing exists: saving figures deletes it.
      final [tree] = await library
          .saveFigures(source.id, [draft(role: SuggestedRole.scenery)]);
      final derived =
          await library.addDrawing(jpeg([2]), origin: WithoutActors(source.id));
      final other = await library.addDrawing(jpeg([3]));
      final [bush] = await library
          .saveFigures(derived.id, [draft(role: SuggestedRole.scenery)]);
      final [house] = await library
          .saveFigures(other.id, [draft(role: SuggestedRole.scenery)]);
      final layout = await library
          .saveBackdrop(base: const PaperBase(SolidLayoutFill(0)), items: [
        for (final f in [tree, bush, house])
          LayoutItem(figure: f.id, x: 0.5, y: 1)
      ]);

      await library.deleteDrawing(source.id);

      expect([for (final d in await library.drawings()) d.id], [other.id]);
      expect([for (final f in await library.figures()) f.id], [house.id]);
      expect([
        for (final i in (await library.backdrop(layout.id))!.items) i.figure
      ], [
        house.id
      ]);
      expect(await library.drawingBytes(derived.id), isNull);
      expect(await library.spriteBytes(tree.id), isNull);
      expect(await library.maskBytes(bush.id), isNull);
      expect(await fileCount(), 2 + 2,
          reason: 'only the other drawing is left');

      await library.deleteDrawing(const DrawingId('nope'));
    });

    test('everything empties the database and the folder', () async {
      final drawing = await library.addDrawing(jpeg([1]));
      final [tree] = await library
          .saveFigures(drawing.id, [draft(role: SuggestedRole.scenery)]);
      await library.saveBackdrop(
          base: const PaperBase(SolidLayoutFill(0)),
          items: [LayoutItem(figure: tree.id, x: 0.5, y: 1)]);

      await library.deleteAll();

      expect(await library.drawings(), isEmpty);
      expect(await library.figures(), isEmpty);
      expect(await library.backdrops(), isEmpty);
      expect(await fileCount(), 0);

      // The library keeps working afterwards.
      await library.addDrawing(jpeg([2]));
      expect(await library.drawings(), hasLength(1));
    });
  });

  group('tags', () {
    late Drawing drawing;
    late Figure fox, tree;
    late SavedBackdrop forest;

    setUp(() async {
      drawing = await library.addDrawing(jpeg([1]));
      [fox, tree] = await library.saveFigures(drawing.id, [
        draft(name: 'Fox'),
        draft(role: SuggestedRole.scenery, name: 'Tree'),
      ]);
      forest = await library.saveBackdrop(
          base: const PaperBase(SolidLayoutFill(0)),
          items: [LayoutItem(figure: tree.id, x: 0.5, y: 1)]);
    });

    test('are set, normalized, read back sorted and counted', () async {
      final tagged = await library.setFigureTags(
          fox.id, ['  knights ', 'Oma\'s   visit', 'Knights', '']);
      expect(tagged.tags, ['knights', "Oma's visit"]);
      expect((await library.figure(fox.id))!.tags, ['knights', "Oma's visit"]);
      expect((await library.figures()).first.tags, ['knights', "Oma's visit"]);
      expect((await library.figures(drawing: drawing.id)).last.tags, isEmpty);
      await library.setFigureTags(tree.id, ['Forest', 'KNIGHTS']);
      final backdrop =
          await library.setBackdropTags(forest.id, ['forest', 'zoo']);
      expect(backdrop.tags, ['forest', 'zoo']);
      expect((await library.backdrop(forest.id))!.tags, ['forest', 'zoo']);
      expect((await library.backdrops()).single.tags, ['forest', 'zoo']);

      expect(await library.allTags(), [
        (tag: 'Forest', count: 2),
        (tag: 'KNIGHTS', count: 2),
        (tag: "Oma's visit", count: 1),
        (tag: 'zoo', count: 1),
      ]);

      // Replacing drops the old ones.
      await library.setFigureTags(fox.id, const []);
      expect((await library.figure(fox.id))!.tags, isEmpty);
    });

    test('stay when a figure is updated, saved again or a backdrop edited',
        () async {
      await library.setFigureTags(fox.id, ['knights']);
      await library.setBackdropTags(forest.id, ['forest']);
      await library.updateFigure(fox.id, name: 'Foxy');
      expect((await library.figure(fox.id))!.tags, ['knights']);
      final [kept] = await library
          .saveFigures(drawing.id, [draft(id: fox.id, name: 'Foxy')]);
      expect(kept.tags, ['knights']);
      expect((await library.figure(fox.id))!.tags, ['knights']);

      final before = (await library.backdrop(forest.id))!;
      final edited = await library.saveBackdrop(
          id: forest.id,
          name: 'Woods',
          base: const PaperBase(SolidLayoutFill(1)),
          items: const []);
      expect(edited.tags, ['forest']);
      expect((await library.backdrop(forest.id))!.tags, ['forest']);
      await library.renameBackdrop(forest.id, 'Wood');
      expect((await library.backdrop(forest.id))!.tags, ['forest']);
      // Tags aren't the recipe: setting them keeps its time.
      final retagged = await library.setBackdropTags(forest.id, ['wood']);
      expect(retagged.updatedAt, edited.updatedAt);
      expect(edited.updatedAt.isAfter(before.updatedAt), isTrue);
      // A copy starts without tags.
      final copy =
          await library.saveBackdrop(base: edited.base, items: edited.items);
      expect(copy.tags, isEmpty);
    });

    test('go with their item', () async {
      await library.setFigureTags(fox.id, ['knights']);
      await library.setFigureTags(tree.id, ['forest']);
      await library.setBackdropTags(forest.id, ['forest']);
      await library.deleteFigure(fox.id);
      expect(await library.allTags(), [(tag: 'forest', count: 2)]);
      await library.deleteBackdrop(forest.id);
      expect(await library.allTags(), [(tag: 'forest', count: 1)]);
      await library.deleteDrawing(drawing.id);
      expect(await library.allTags(), isEmpty);
    });

    test('need a known item', () async {
      expect(() => library.setFigureTags(const FigureId('nope'), ['a']),
          throwsArgumentError);
      expect(() => library.setBackdropTags(const BackdropId('nope'), ['a']),
          throwsArgumentError);
    });

    test('a write emits on changes', () async {
      var count = 0;
      final subscription = library.changes.listen((_) => count++);
      addTearDown(subscription.cancel);
      await library.setFigureTags(fox.id, ['a']);
      await library.setBackdropTags(forest.id, ['b']);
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
        .saveFigures(drawing.id, [draft(role: SuggestedRole.scenery)]);
    await library.updateFigure(tree.id, name: 'Tree');
    final layout = await library.saveBackdrop(
        base: const PaperBase(SolidLayoutFill(0)),
        items: [LayoutItem(figure: tree.id, x: 0.5, y: 1)]);
    await library.deleteBackdrop(layout.id);
    await library.deleteDrawing(drawing.id);
    await library.deleteAll();
    await library.drawings(); // reads don't emit
    await pumpEventQueue();

    expect(count, 7);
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

  test('the real codec reads the size and makes a 512 px thumbnail', () async {
    final real = open(DrawingsDatabase(NativeDatabase.memory()),
        inspect: inspectDrawing);
    addTearDown(real.close);
    final owl =
        await File('test/fixtures/drawings/real/painted-owl-on-branch.jpg')
            .readAsBytes();

    final drawing = await real.addDrawing(owl);

    final inspected = await inspectDrawing(owl);
    expect(drawing.widthPx, inspected.width);
    expect(drawing.heightPx, inspected.height);
    final thumbnail =
        await inspectDrawing((await real.thumbnailBytes(drawing.id))!);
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
