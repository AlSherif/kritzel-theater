// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'background_plates.dart';
import 'drawing_library.dart';
import 'figure.dart';
import 'ids.dart';

/// The drawings whose automatic plate (ADR-0015) still has to be painted again because a
/// cut-out of theirs was deleted (architecture review B9): marked before the delete, cleared once
/// the plate is painted, and repainted by the plate backfill at the next start while still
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

  /// Deletes [figure] (its record, files, tags, metadata and parts record) and, for a cut-out,
  /// paints its drawing's automatic plate again in the background: one cut-out fewer is painted
  /// out, so its area shows the drawing again. A refresh that fails (or doesn't finish) is
  /// redone by the plate backfill at the next start. Stage sets that showed it skip it. Throws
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
    await _marks.mark(figure.drawing);
    await delete();
    unawaited(_refresh(figure.drawing));
  }

  /// Paints [drawing]'s automatic plate again and clears its mark; on a failure the mark stays.
  Future<void> _refresh(DrawingId drawing) async {
    try {
      await _plates.refresh(drawing);
      await _marks.clear(drawing);
    } on Object {
      // Still marked: the plate backfill paints it at the next start.
    }
  }
}
