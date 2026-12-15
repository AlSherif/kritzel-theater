// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../data/ai/openrouter_drawing_analyzer.dart';
import '../data/drift_drawing_library.dart';
import '../data/metadata_backfill.dart';
import '../data/plate_backfill.dart';
import '../data/thumbnail_backfill.dart';
import '../data/imaging/opencv_actor_remover.dart';
import '../data/imaging/opencv_backdrop_renderer.dart';
import '../data/imaging/opencv_figure_cutter.dart';
import '../data/imaging/opencv_paper.dart';
import '../data/imaging/opencv_segmenter.dart';
import '../data/picker_photo_source.dart';
import '../domain/actor_free.dart';
import '../domain/backdrop_handover.dart';
import '../domain/background_plates.dart';
import '../domain/drawing_analysis.dart';
import '../domain/drawing_library.dart';
import '../domain/ids.dart';
import '../domain/flat_images.dart';
import '../domain/review_ports.dart';
import '../domain/scan_ports.dart';
import '../domain/segmenter.dart';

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

/// Where the scan flow gets its photos: the system camera and photo picker. Tests override it
/// with a fake source.
final photoSourceProvider = Provider<PhotoSource>((ref) => PickerPhotoSource());

/// Finds and straightens the paper in a photo (OpenCV, off the UI isolate).
final paperScannerProvider =
    Provider<PaperScanner>((ref) => const OpenCvPaper());

/// The AI scan of a drawing and the parts of a figure, through `ai_access`'s gateway (ADR-0017;
/// used from plan 3 on). Tests override it with a fake.
final drawingAnalyzerProvider = Provider<DrawingAnalyzer>(
    (ref) => OpenRouterDrawingAnalyzer(ref.watch(aiGatewayProvider)));

/// Finds the figure candidates in a saved drawing (OpenCV on the device, off the UI isolate).
final segmenterProvider = Provider<Segmenter>((ref) => const OpenCvSegmenter());

/// The review's image work: working image, "refine edge" (GrabCut), sprites and masks for the
/// library (OpenCV on the device, off the UI isolate). Tests override it with a fake.
final figureCutterProvider =
    Provider<FigureCutter>((ref) => const OpenCvFigureCutter());

/// Paints figures out of a drawing for background plates (tests override it with a fake).
final actorRemoverProvider =
    Provider<ActorRemover>((ref) => const OpenCvActorRemover());

/// Background plates of the library's scanned drawings (ADR-0015).
final backgroundPlatesProvider = Provider<BackgroundPlates>((ref) =>
    BackgroundPlates(
        ref.watch(drawingLibraryProvider), ref.watch(actorRemoverProvider)));

/// Paints flattened backdrop images (tests override it with a fake).
final backdropRendererProvider =
    Provider<BackdropRenderer>((ref) => const OpenCvBackdropRenderer());

/// Flat images from library figures, for the stage sets of `stories` (ADR-0015).
final flatImagesProvider = Provider<FlatImages>((ref) => FlatImages(
    ref.watch(drawingLibraryProvider), ref.watch(backdropRendererProvider)));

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
