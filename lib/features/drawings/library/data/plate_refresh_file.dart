// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

import '../domain/figure_deleter.dart';
import '../domain/ids.dart';
import 'drawing_files.dart';

/// [PlateRefreshMarks] in a text file of the library's folder (one drawing id per line,
/// `plates_to_repaint.txt`), so a mark outlives the app. Writes run one at a time and replace
/// the file through a temporary file; the file goes with the library's other files.
final class FilePlateRefreshMarks implements PlateRefreshMarks {
  FilePlateRefreshMarks(this._files);

  final DrawingFiles _files;
  Future<void> _last = Future.value();

  @override
  Future<void> mark(DrawingId drawing) =>
      _change((ids) => ids.add(drawing.value));

  @override
  Future<void> clear(DrawingId drawing) =>
      _change((ids) => ids.remove(drawing.value));

  @override
  Future<Set<DrawingId>> marked() async =>
      {for (final id in await _read()) DrawingId(id)};

  Future<Set<String>> _read() async {
    final bytes = await _files.read(await _files.plateRefreshMarks());
    if (bytes == null) return {};
    return {
      // A damaged file still gives the ids it can.
      for (final line in const LineSplitter()
          .convert(utf8.decode(bytes, allowMalformed: true)))
        if (line.trim().isNotEmpty) line.trim(),
    };
  }

  /// Applies [change] to the marked ids, one change after another; the file is rewritten only
  /// if they changed.
  Future<void> _change(bool Function(Set<String> ids) change) {
    final next = _last.then((_) async {
      final ids = await _read();
      if (!change(ids)) return;
      final file = await _files.plateRefreshMarks();
      if (ids.isEmpty) return _files.delete([file]);
      await _files.write(
          file, Uint8List.fromList(utf8.encode('${ids.join('\n')}\n')));
    });
    // A failed write fails this call only, not the ones after it.
    _last = next.catchError((Object _) {});
    return next;
  }
}
