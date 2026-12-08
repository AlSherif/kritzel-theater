// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import '../domain/ids.dart';

/// The library's files under one root folder (`<app documents>/drawings/` on the device):
/// `drawings/<id>.jpg`, `thumbs/<id>.png`, `sprites/<id>.png`, `masks/<id>.png`.
///
/// Writes go to a temporary name and are renamed, so a crash leaves no half file. A missing file
/// reads as null.
class DrawingFiles {
  DrawingFiles(Future<Directory> Function() root) : _root = root;

  final Future<Directory> Function() _root;
  Future<Directory>? _resolved;

  Future<Directory> get root => _resolved ??= _root();

  Future<File> drawing(DrawingId id) => _file('drawings', '${id.value}.jpg');
  Future<File> thumbnail(DrawingId id) => _file('thumbs', '${id.value}.png');
  Future<File> sprite(FigureId id) => _file('sprites', '${id.value}.png');
  Future<File> mask(FigureId id) => _file('masks', '${id.value}.png');

  /// The files of [drawing] (its image and thumbnail).
  Future<List<File>> drawingFiles(DrawingId drawing) async =>
      [await this.drawing(drawing), await thumbnail(drawing)];

  /// The files of [figure] (its sprite and mask).
  Future<List<File>> figureFiles(FigureId figure) async =>
      [await sprite(figure), await mask(figure)];

  Future<File> _file(String folder, String name) async =>
      File('${(await root).path}/$folder/$name');

  /// Writes [bytes] to [file] through a temporary file and a rename.
  Future<void> write(File file, Uint8List bytes) async {
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(file.path);
  }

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
