// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

import '../data/ai/openrouter_stage_set_analyzer.dart';
import '../data/ai/stage_set_input.dart';
import '../data/backdrop_import.dart';
import '../data/drift_stage_set_library.dart';
import '../data/library_flat_painter.dart';
import '../data/library_light_lookup.dart';
import '../data/library_plate_store.dart';
import '../data/pack_sample_stage_sets.dart';
import '../data/stories_database.dart';
import '../domain/sample_stage_sets.dart';
import '../domain/screen_lights.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_flats.dart';
import '../domain/stage_set_analysis.dart';
import '../domain/stage_set_catalog.dart';
import '../domain/stage_set_from_pictures_use_case.dart';
import '../domain/stage_set_library.dart';
import '../domain/stage_set_plates.dart';

/// `stories.sqlite` on this device, opened once and shared by the parts that keep tables in it
/// (ADR-0018 amendment: the stage set library and the story library); closed with the scope.
/// Only other parts' `data/` name its type; their providers pass it on.
final storiesDatabaseProvider = Provider<StoriesDatabase>((ref) {
  final db = StoriesDatabase.onDevice();
  ref.onDispose(db.close);
  return db;
});

/// The family's stage sets on this device (`stories.sqlite` and `<documents>/stories/`). Tests
/// override it (e.g. with a library on an in-memory database and a temporary folder).
///
/// When it is first used, the M2.5 saved backdrops are imported as stage sets in the background
/// (ADR-0015).
final stageSetLibraryProvider = Provider<StageSetLibrary>((ref) {
  final library =
      DriftStageSetLibrary.onDevice(ref.watch(storiesDatabaseProvider));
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

/// Installs the sample pack's stage sets (plan sample-stories) into the stage set store and
/// paints their flat images after the install (plan sample-pack-artefacts).
final sampleStageSetsProvider = Provider<SampleStageSets>((ref) =>
    PackSampleStageSets(ref.watch(stageSetLibraryProvider),
        flats: () => ref.read(stageSetFlatsProvider)));

/// The light words of figures and the light sources of plates, read from `drawings`' figure
/// catalog (plan lights-and-toolkit); the writer lists a place's lights with it (plan
/// writer-looks).
final lightLookupProvider = Provider<LightLookup>(
    (ref) => LibraryLightLookup(ref.watch(figureCatalogProvider)));

/// Flat images of the stage sets' screens, painted with the drawings module's flat images; the
/// screens' light figures stay out of them and play as layers (plan lights-and-toolkit).
final stageSetFlatsProvider = Provider<StageSetFlats>((ref) => StageSetFlats(
    ref.watch(stageSetLibraryProvider),
    LibraryFlatPainter(ref.watch(flatImagesProvider)),
    lights: ref.watch(lightLookupProvider)));

/// The core of "Make a stage set from pictures" as a use case: plates, drafts, the save with
/// its flat images.
final stageSetFromPicturesProvider = Provider<StageSetFromPictures>((ref) =>
    StageSetFromPictures(
        figures: ref.watch(figureCatalogProvider),
        plates: ref.watch(backgroundPlatesProvider),
        stageSets: ref.watch(stageSetLibraryProvider),
        flats: ref.watch(stageSetFlatsProvider)));

/// What the theater reads of the stage sets (ADR-0023): the store and the flat images behind
/// the narrow [StageSetCatalog].
final stageSetCatalogProvider = Provider<StageSetCatalog>((ref) =>
    LibraryStageSetCatalog(
        ref.watch(stageSetLibraryProvider), ref.watch(stageSetFlatsProvider)));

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

/// Who uses a stage set or a screen (plan story-store, Decision 4): unwired
/// ([UnwiredResourceUsage]: a delete doesn't go ahead, review D6) until the app wires the
/// stories' usage in (`storiesUsageOverrides`, applied by the composition root), so the stage
/// set part never reaches the story library itself.
final stageSetUsageProvider =
    Provider<ResourceUsage>((ref) => const UnwiredResourceUsage());
