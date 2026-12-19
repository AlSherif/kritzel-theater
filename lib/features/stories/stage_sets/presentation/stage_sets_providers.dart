// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

import '../data/ai/openrouter_stage_set_analyzer.dart';
import '../data/ai/stage_set_input.dart';
import '../data/backdrop_import.dart';
import '../data/drift_stage_set_library.dart';
import '../data/library_flat_painter.dart';
import '../data/library_plate_store.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_flats.dart';
import '../domain/stage_set_analysis.dart';
import '../domain/stage_set_library.dart';
import '../domain/stage_set_plates.dart';

/// The family's stage sets on this device (`stories.sqlite` and `<documents>/stories/`). Tests
/// override it (e.g. with a library on an in-memory database and a temporary folder).
///
/// When it is first used, the M2.5 saved backdrops are imported as stage sets in the background
/// (ADR-0015).
final stageSetLibraryProvider = Provider<StageSetLibrary>((ref) {
  final library = DriftStageSetLibrary.onDevice();
  final plates = ref.read(backgroundPlatesProvider);
  final import = BackdropImport(library, ref.read(backdropHandoverProvider),
      (drawing) async => (await plates.refresh(drawing))?.id);
  unawaited(import.run());
  ref.onDispose(() {
    import.stop();
    library.close();
  });
  return library;
});

/// Flat images of the stage sets' screens, painted with the drawings module's flat images.
final stageSetFlatsProvider = Provider<StageSetFlats>((ref) => StageSetFlats(
    ref.watch(stageSetLibraryProvider),
    LibraryFlatPainter(ref.watch(flatImagesProvider))));

/// Deletes background plates made for stage sets once nothing uses them.
final plateTidierProvider = Provider<PlateTidier>((ref) => PlateTidier(
    ref.watch(stageSetLibraryProvider),
    LibraryPlateStore(ref.watch(figureCatalogProvider),
        ref.watch(backgroundPlatesProvider))));

/// "Let the AI describe this stage set" (plan stage-set-drafts): the analysis on `ai_access`'s
/// gateway. Tests override it with a fake (no request leaves the test).
final stageSetAnalyzerProvider = Provider<StageSetAnalyzer>((ref) =>
    OpenRouterStageSetAnalyzer(ref.watch(aiGatewayProvider),
        sheet: ref.watch(contactSheetsProvider).compose));

/// Prepares what "Let the AI describe this stage set" sends: the painted scenes and the placed
/// figures' texts ([stageSetAnalysisInput]). Tests may override it.
final stageSetAnalysisInputProvider = Provider<
        Future<StageSetAnalysisInput> Function(StageSet set, String language)>(
    (ref) => (set, language) => stageSetAnalysisInput(set,
        painter: LibraryFlatPainter(ref.read(flatImagesProvider)),
        library: ref.read(figureCatalogProvider),
        language: language));
