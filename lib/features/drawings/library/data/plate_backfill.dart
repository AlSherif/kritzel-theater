// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import '../domain/background_plates.dart';
import '../domain/drawing.dart';
import '../domain/drawing_library.dart';
import '../domain/figure_deleter.dart';
import '../domain/ids.dart';

/// Makes, in the background, the automatic background plate (ADR-0015) of every scanned drawing
/// that has none, and paints again the plates still marked after a delete ([PlateRefreshMarks],
/// architecture review B9; the mark is cleared once painted): one drawing at a time (oldest
/// first), off the UI isolate (the remover runs in its own isolate). Idempotent and safe to interrupt: each plate is stored on its own, and a
/// stopped or failed run leaves the rest for the next start. A drawing whose plate can't be made
/// is skipped in this run.
class PlateBackfill {
  PlateBackfill(this._library, this._plates, {PlateRefreshMarks? marks})
      : _marks = marks ?? MemoryPlateRefreshMarks();

  final DrawingLibrary _library;
  final BackgroundPlates _plates;
  final PlateRefreshMarks _marks;
  bool _stopped = false;
  Future<int>? _running;

  /// Runs one pass (a second call while it runs returns the same pass); completes with the
  /// number of plates made. Never throws.
  Future<int> run() => _running ??= _run().whenComplete(() => _running = null);

  /// Stops after the drawing being painted.
  void stop() => _stopped = true;

  Future<int> _run() async {
    var done = 0;
    final List<Drawing> missing;
    final Set<DrawingId> marked;
    try {
      final withPlate = {
        for (final figure in await _library.figures(withPlates: true))
          if (figure.isAutomaticPlate) figure.drawing,
      };
      marked = await _marks.marked();
      final drawings = await _library.drawings();
      // A marked drawing deleted since needs no plate.
      final known = {for (final drawing in drawings) drawing.id};
      for (final gone in marked.difference(known)) {
        await _marks.clear(gone);
      }
      missing = [
        for (final drawing in drawings.reversed)
          if (drawing.origin is Scanned &&
              (!withPlate.contains(drawing.id) || marked.contains(drawing.id)))
            drawing,
      ];
    } on Object {
      return done; // The library was closed.
    }
    for (final drawing in missing) {
      if (_stopped) break;
      try {
        // A review save may have made it meanwhile: refresh then just repaints it once.
        final painted = await _plates.refresh(drawing.id);
        if (marked.contains(drawing.id)) await _marks.clear(drawing.id);
        if (painted != null) done++;
      } on Object {
        // Unreadable files or a closed library: skipped, tried again on the next start.
      }
    }
    return done;
  }
}
