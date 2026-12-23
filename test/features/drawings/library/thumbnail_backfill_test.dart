// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_images.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_thumbnail.dart';
import 'package:kritzel_theater/features/drawings/library/data/thumbnail_backfill.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

/// The old thumbnail format (any bytes do for the backfill).
final _png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late Directory root;
  late DriftDrawingLibrary library;
  late Uint8List owl;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('thumbnail_backfill_test');
    library = DriftDrawingLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => root),
      inspect: inspectDrawing,
    );
    owl = await File(
            'test/fixtures/drawings/photos/painted-elephant-with-balloons.jpg')
        .readAsBytes();
  });

  tearDown(() async {
    await library.close();
    await root.delete(recursive: true);
  });

  File jpgOf(Drawing d) => File('${root.path}/thumbs/${d.id.value}.jpg');
  File pngOf(Drawing d) => File('${root.path}/thumbs/${d.id.value}.png');

  /// A drawing as plans before scan-session stored it: a PNG thumbnail, no JPEG one.
  Future<Drawing> legacyDrawing() async {
    final drawing = await library.addDrawing(owl);
    await jpgOf(drawing).delete();
    await pngOf(drawing).writeAsBytes(_png);
    return drawing;
  }

  test('the thumbnail encoder writes a JPEG of the given size', () async {
    const width = 6, height = 4;
    final rgba = Uint8List(width * height * 4)..fillRange(0, 24 * 4, 200);
    final jpeg = await encodeThumbnailJpeg(rgba, width, height);
    expect(jpeg.take(2), [0xFF, 0xD8]);
    final decoded = await inspectDrawing(jpeg);
    expect((decoded.width, decoded.height), (width, height));
    expect(() => encodeThumbnailJpegSync(Uint8List(3), width, height),
        throwsArgumentError);
  });

  test('old PNG thumbnails are read until the backfill converts them',
      () async {
    final old = await legacyDrawing();
    final current = await library.addDrawing(owl);
    expect(await library.thumbnailBytes(old.id), _png);
    expect(await library.legacyThumbnails(), [old.id]);

    expect(await ThumbnailBackfill(library).run(), 1);

    expect(await pngOf(old).exists(), isFalse);
    expect(await jpgOf(old).exists(), isTrue);
    final converted = (await library.thumbnailBytes(old.id))!;
    expect(converted.take(2), [0xFF, 0xD8]);
    final size = await inspectDrawing(converted);
    expect(
        size.width > size.height ? size.width : size.height, thumbnailLongSide);
    expect(await jpgOf(current).exists(), isTrue);
    // Idempotent: nothing left to do.
    expect(await library.legacyThumbnails(), isEmpty);
    expect(await ThumbnailBackfill(library).run(), 0);
  });

  test('a missing drawing file leaves the PNG in place', () async {
    final drawing = await legacyDrawing();
    await File('${root.path}/drawings/${drawing.id.value}.jpg').delete();

    expect(await ThumbnailBackfill(library).run(), 0);

    expect(await pngOf(drawing).exists(), isTrue);
    expect(await jpgOf(drawing).exists(), isFalse);
    expect(await library.thumbnailBytes(drawing.id), _png);
  });

  test('a stopped backfill leaves the rest for the next start', () async {
    await legacyDrawing();
    await legacyDrawing();
    final backfill = ThumbnailBackfill(library)..stop();
    expect(await backfill.run(), 0);
    expect(await library.legacyThumbnails(), hasLength(2));
    expect(await ThumbnailBackfill(library).run(), 2);
  });

  test('deleting a drawing deletes an old PNG thumbnail too', () async {
    final drawing = await legacyDrawing();
    await library.deleteDrawing(drawing.id);
    expect(await pngOf(drawing).exists(), isFalse);
  });
}
