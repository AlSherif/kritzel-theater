// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

import '../data/drift_drawing_library.dart';
import '../data/metadata_backfill.dart';
import '../data/pack_sample_drawings.dart';
import '../data/plate_backfill.dart';
import '../data/thumbnail_backfill.dart';
import '../data/imaging/opencv_actor_remover.dart';
import '../domain/actor_free.dart';
import '../domain/backdrop_handover.dart';
import '../domain/background_plates.dart';
import '../domain/drawing_library.dart';
import '../domain/figure_deleter.dart';
import '../domain/figure_catalog.dart';
import '../domain/ids.dart';
import '../domain/sample_drawings.dart';

/// The family's drawing library on this device. Tests override it (e.g. with a library on an
/// in-memory database and a temporary folder).
///
/// When it is first used, the M2.5 actor-free drawings are deleted (plan default-roles), the
/// scanned drawings without an automatic background plate get one and the plates still marked
/// after a delete are painted again (ADR-0015, architecture review B9), then the drawings
/// and figures without a measurement of the current rules are measured (ADR-0014), and last the
/// old PNG thumbnails become JPEG (plan scan-session), all in the background.
final drawingLibraryProvider = Provider<DrawingLibrary>((ref) {
  final library = DriftDrawingLibrary.onDevice();
  final plates = PlateBackfill(
      library, BackgroundPlates(library, const OpenCvActorRemover()),
      marks: library.plateRefreshMarks);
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

/// Which drawings' automatic plates are still to be painted again after a delete (architecture
/// review B9): the library's file, or marks kept in memory for a test's fake library.
final plateRefreshMarksProvider = Provider<PlateRefreshMarks>(
    (ref) => switch (ref.watch(drawingLibraryProvider)) {
          final DriftDrawingLibrary library => library.plateRefreshMarks,
          _ => MemoryPlateRefreshMarks(),
        });

/// Deletes a figure the one way the library tabs and the AI results share (plan
/// ai-review-fixes, Decision 1): [FigureDeleter].
final figureDeleterProvider = Provider<FigureDeleter>((ref) => FigureDeleter(
    ref.watch(drawingLibraryProvider),
    ref.watch(backgroundPlatesProvider),
    ref.watch(plateRefreshMarksProvider)));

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

/// Installs `drawings`' part of the app's sample pack (plan sample-stories): on the library
/// itself, or nothing (no drawing installed) for a test's fake library.
final sampleDrawingsProvider = Provider<SampleDrawings>(
    (ref) => switch (ref.watch(drawingLibraryProvider)) {
          final DriftDrawingLibrary library =>
            PackSampleDrawings(library, ref.watch(backgroundPlatesProvider)),
          _ => const _NoSampleDrawings(),
        });

class _NoSampleDrawings implements SampleDrawings {
  const _NoSampleDrawings();

  @override
  Future<Set<String>> install(SampleFiles files, Iterable<String> ids) async =>
      const {};
}

/// Where the library's figures, plates and drawings are used (plan story-store, Decision 4):
/// unwired ([UnwiredResourceUsage]: a delete doesn't go ahead, review D6) until the app wires in
/// the stories' answer (`lib/app/app_overrides.dart`), so the drawings module never reaches
/// `stories`. Asked before a delete, for a figure's "Used in" and the Figures tab's view by
/// story.
final resourceUsageProvider =
    Provider<ResourceUsage>((ref) => const UnwiredResourceUsage());
