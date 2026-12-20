// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../domain/ids.dart';

/// The library's files under one root folder (`<app documents>/drawings/` on the device):
/// `drawings/<id>.jpg`, `thumbs/<id>.jpg`, `sprites/<id>.png`, `masks/<id>.png`, and
/// `sprites/<id>.jpg` for a background plate (an opaque JPEG, no mask; ADR-0015). Thumbnails
/// made before plan scan-session are `thumbs/<id>.png` until the thumbnail backfill converts
/// them.
///
/// Writes go to a temporary name and are renamed, so a crash leaves no half file. A missing file
/// reads as null.
class DrawingFiles {
  DrawingFiles(Future<Directory> Function() root, {Random? random})
      : _root = root,
        _random = random ?? Random.secure();

  final Future<Directory> Function() _root;
  final Random _random;
  Future<Directory>? _resolved;

  Future<Directory> get root => _resolved ??= _root();

  Future<File> drawing(DrawingId id) => _file('drawings', '${id.value}.jpg');
  Future<File> thumbnail(DrawingId id) => _file('thumbs', '${id.value}.jpg');

  /// A thumbnail in the old PNG format, if it is still there.
  Future<File> legacyThumbnail(DrawingId id) =>
      _file('thumbs', '${id.value}.png');
  Future<File> sprite(FigureId id) => _file('sprites', '${id.value}.png');
  Future<File> mask(FigureId id) => _file('masks', '${id.value}.png');
  Future<File> plateSprite(FigureId id) => _file('sprites', '${id.value}.jpg');

  /// The files of [drawing] (its image and thumbnail, an old PNG thumbnail included).
  Future<List<File>> drawingFiles(DrawingId drawing) async => [
        await this.drawing(drawing),
        await thumbnail(drawing),
        await legacyThumbnail(drawing),
      ];

  /// The files of [figure] (its sprite and mask; a plate's JPEG sprite).
  Future<List<File>> figureFiles(FigureId figure) async =>
      [await sprite(figure), await mask(figure), await plateSprite(figure)];

  /// The drawings whose automatic plate is still to be painted again (`PlateRefreshMarks`),
  /// one id per line.
  Future<File> plateRefreshMarks() async =>
      File('${(await root).path}/plates_to_repaint.txt');

  Future<File> _file(String folder, String name) async =>
      File('${(await root).path}/$folder/$name');

  /// Writes [bytes] to [file] through a temporary file and a rename.
  Future<void> write(File file, Uint8List bytes) async =>
      commit(await stage(file, bytes), file);

  /// Writes [bytes] to a new temporary file next to [file] (a unique name, so concurrent writes
  /// don't clash) and returns it; [commit] or [discard] it afterwards.
  Future<File> stage(File file, Uint8List bytes) async {
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.${newRandomId(_random)}.tmp');
    try {
      await temp.writeAsBytes(bytes, flush: true);
    } catch (_) {
      await delete([temp]);
      rethrow;
    }
    return temp;
  }

  /// Moves a [staged] file to [file], replacing it.
  Future<void> commit(File staged, File file) async {
    await staged.rename(file.path);
  }

  /// Deletes staged files that won't be committed.
  Future<void> discard(Iterable<File> staged) => delete(staged);

  /// The bytes of [file], or null if it doesn't exist.
  Future<Uint8List?> read(File file) async {
    try {
      return await file.readAsBytes();
    } on PathNotFoundException {
      return null;
    }
  }

  /// Deletes [files]; missing ones are skipped.
  Future<void> delete(Iterable<File> files) async {
    for (final file in files) {
      try {
        await file.delete();
      } on PathNotFoundException {
        // Already gone.
      }
    }
  }

  /// Deletes every file of the library.
  Future<void> deleteAll() async {
    final dir = await root;
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
