// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'background_plates.dart';
import 'drawing_library.dart';
import 'figure.dart';
import 'ids.dart';

/// The drawings whose plates (ADR-0015: the automatic one, and since ADR-0034 the ones made on
/// request that had painted the figure out) still have to be painted again because a cut-out
/// of theirs was deleted (architecture review B9): marked before the delete, cleared once the
/// plates are painted, and repainted by the plate backfill at the next start while still
/// marked (the refresh failed or the app ended first).
abstract interface class PlateRefreshMarks {
  Future<void> mark(DrawingId drawing);

  Future<void> clear(DrawingId drawing);

  Future<Set<DrawingId>> marked();
}

/// [PlateRefreshMarks] kept only while the app runs (a library without a folder of its own,
/// e.g. a test's fake).
final class MemoryPlateRefreshMarks implements PlateRefreshMarks {
  final _marked = <DrawingId>{};

  @override
  Future<void> mark(DrawingId drawing) async => _marked.add(drawing);

  @override
  Future<void> clear(DrawingId drawing) async => _marked.remove(drawing);

  @override
  Future<Set<DrawingId>> marked() async => {..._marked};
}

/// Deletes figures: the Figures tab's delete (behind the parent gate) and the AI results'
/// "Not a figure: back to the background" (a correction of the scan, no gate; plan
/// ai-review-fixes, Decision 1).
class FigureDeleter {
  FigureDeleter(this._library, this._plates, this._marks);

  final DrawingLibrary _library;
  final BackgroundPlates _plates;
  final PlateRefreshMarks _marks;

  /// The refreshes this deleter still runs, per drawing: the mark is cleared after the last.
  final _running = <DrawingId, int>{};

  /// Deletes [figure] (its record, files, tags, metadata and parts record) and, for a cut-out,
  /// paints again in the background every plate of its drawing that had painted it out: the
  /// automatic plate, and each plate made on request whose recipe named it, in place and under
  /// the same id (ADR-0034), so a stage set made from the picture shows the figure in its
  /// background again instead of a patch. A refresh that fails (or doesn't finish) is redone
  /// by the plate backfill at the next start. Stage sets that showed it skip it. Throws
  /// an [ArgumentError] for the automatic plate, which goes only with its drawing.
  Future<void> delete(Figure figure) =>
      _deleting(figure, () => _library.deleteFigure(figure.id));

  /// "Not a figure: back to the background" (plan exploration-fixes, Decision 1): deletes
  /// [figure] like [delete] and records its AI finding as rejected, so the cut assist never
  /// offers it again for that scan ([DrawingLibrary.putBackIntoBackground]). A figure not
  /// matched to a finding (e.g. found by the AI but its finding no longer in the record) is
  /// deleted like [delete]. The plate is painted again as by [delete].
  Future<void> putBackIntoBackground(Figure figure) async {
    final record = await _library.analysis(figure.drawing);
    if (record?.applied.of(figure.id) == null || figure.isAutomaticPlate) {
      return delete(figure);
    }
    return _deleting(figure, () => _library.putBackIntoBackground(figure.id));
  }

  /// Runs [delete]; for a cut-out, marks its drawing first and starts the plate's refresh after.
  Future<void> _deleting(Figure figure, Future<void> Function() delete) async {
    if (figure.isPlate) return delete();
    // Marked first: a refresh lost to a failure or the app's end is redone at the next start.
    // The mark is a help, never a condition: a delete goes on without it (code review).
    await _mark(figure.drawing);
    await delete();
    unawaited(_refresh(figure.drawing));
  }

  Future<void> _mark(DrawingId drawing) async {
    try {
      await _marks.mark(drawing);
    } on Object {
      // Unmarked: only a failed refresh is then not redone.
    }
  }

  /// Paints [drawing]'s plates again (the automatic one, then those made on request that
  /// name a figure that is gone) and clears its mark after the last refresh this deleter runs
  /// for it; a failed one marks it again (the plate backfill may have cleared the
  /// mark meanwhile).
  Future<void> _refresh(DrawingId drawing) async {
    _running[drawing] = (_running[drawing] ?? 0) + 1;
    var failed = false;
    try {
      await _plates.refresh(drawing);
      // The plates made on request that had painted the figure out, in place (ADR-0034).
      await _plates.forgetGone(drawing);
    } on Object {
      failed = true;
    }
    final left = _running[drawing]! - 1;
    if (left == 0) {
      _running.remove(drawing);
    } else {
      _running[drawing] = left;
    }
    try {
      if (failed) {
        await _marks.mark(drawing);
      } else if (left == 0) {
        await _marks.clear(drawing);
      }
    } on Object {
      // A mark that can't be written: the plate stays as it is (failed) or is marked once more.
    }
  }
}
