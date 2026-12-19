// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

import '../data/drift_drawing_library.dart';
import '../data/metadata_backfill.dart';
import '../data/plate_backfill.dart';
import '../data/thumbnail_backfill.dart';
import '../data/imaging/opencv_actor_remover.dart';
import '../domain/actor_free.dart';
import '../domain/backdrop_handover.dart';
import '../domain/background_plates.dart';
import '../domain/drawing_library.dart';
import '../domain/figure.dart';
import '../domain/figure_catalog.dart';
import '../domain/ids.dart';

/// The family's drawing library on this device. Tests override it (e.g. with a library on an
/// in-memory database and a temporary folder).
///
/// When it is first used, the M2.5 actor-free drawings are deleted (plan default-roles), the
/// scanned drawings without an automatic background plate get one (ADR-0015), then the drawings
/// and figures without a measurement of the current rules are measured (ADR-0014), and last the
/// old PNG thumbnails become JPEG (plan scan-session), all in the background.
final drawingLibraryProvider = Provider<DrawingLibrary>((ref) {
  final library = DriftDrawingLibrary.onDevice();
  final plates = PlateBackfill(
      library, BackgroundPlates(library, const OpenCvActorRemover()));
  final measuring = MetadataBackfill(library);
  final thumbnails = ThumbnailBackfill(library);
  // One after the other: all decode whole drawings. The plates first, so they are measured in
  // the same start.
  unawaited(library
      .removeActorFreeDrawings()
      .then((_) => 0, onError: (Object _) => 0)
      .then((_) => plates.run())
      .then((_) => measuring.run())
      .then((_) => thumbnails.run()));
  ref.onDispose(() {
    plates.stop();
    measuring.stop();
    thumbnails.stop();
    library.close();
  });
  return library;
});

/// What other modules read of the library ([FigureCatalog], ADR-0018): the library itself, so a
/// test that overrides [drawingLibraryProvider] overrides this too.
final figureCatalogProvider =
    Provider<FigureCatalog>((ref) => ref.watch(drawingLibraryProvider));

/// Paints figures out of a drawing for background plates (tests override it with a fake).
final actorRemoverProvider =
    Provider<ActorRemover>((ref) => const OpenCvActorRemover());

/// Background plates of the library's scanned drawings (ADR-0015).
final backgroundPlatesProvider = Provider<BackgroundPlates>((ref) =>
    BackgroundPlates(
        ref.watch(drawingLibraryProvider), ref.watch(actorRemoverProvider)));

/// Deletes a figure the one way the library tabs and the AI results share (plan
/// ai-review-fixes, Decision 1): [delete].
final figureDeleterProvider = Provider<FigureDeleter>((ref) => FigureDeleter(
    ref.watch(drawingLibraryProvider), ref.watch(backgroundPlatesProvider)));

/// Deletes figures: the Figures tab's delete (behind the parent gate) and the AI results'
/// "Not a figure: back to the background" (a correction of the scan, no gate).
class FigureDeleter {
  FigureDeleter(this._library, this._plates);

  final DrawingLibrary _library;
  final BackgroundPlates _plates;

  /// Deletes [figure] (its record, files, tags, metadata and parts record) and, for a cut-out,
  /// paints its drawing's automatic plate again in the background: one cut-out fewer is painted
  /// out, so its area shows the drawing again. Stage sets that showed it skip it. Throws an
  /// [ArgumentError] for the automatic plate, which goes only with its drawing.
  Future<void> delete(Figure figure) async {
    await _library.deleteFigure(figure.id);
    if (!figure.isPlate) {
      unawaited(_plates.refresh(figure.drawing).then((_) {}, onError: (_) {}));
    }
  }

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
    await _library.putBackIntoBackground(figure.id);
    if (!figure.isPlate) {
      unawaited(_plates.refresh(figure.drawing).then((_) {}, onError: (_) {}));
    }
  }
}

/// The handover of the M2.5 saved backdrops to `stories` (ADR-0015): the library itself, or none
/// when a test's library has no legacy tables.
final backdropHandoverProvider = Provider<BackdropHandover>(
    (ref) => switch (ref.watch(drawingLibraryProvider)) {
          final BackdropHandover handover => handover,
          _ => const _NoHandover(),
        });

class _NoHandover implements BackdropHandover {
  const _NoHandover();

  @override
  Future<List<LegacyBackdrop>> pending() async => const [];

  @override
  Future<void> finish(BackdropId id) async {}
}

/// Where the library's figures, plates and drawings are used (plan story-store, Decision 4):
/// "no users" until the app wires in the stories' answer (`lib/app`), so the drawings module
/// never reaches `stories`. Asked before a delete, for a figure's "Used in" and the Figures
/// tab's view by story.
final resourceUsageProvider =
    Provider<ResourceUsage>((ref) => const NoResourceUsage());
