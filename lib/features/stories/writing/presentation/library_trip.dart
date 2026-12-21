// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kritzel_theater/features/drawings/drawings.dart' show FigureId;
import 'package:material_ui/material_ui.dart';

import '../../stage_sets/stage_sets.dart' show StageSetId;

/// What the family collected on a trip from the story maker into the library ("Add to my
/// story"; plan story-types-b-c, Decision 10): stage sets and figures, in the order added.
final class LibraryTrip {
  LibraryTrip(
      {List<StageSetId> stageSets = const [],
      List<FigureId> figures = const []})
      : stageSets = List.unmodifiable(stageSets),
        figures = List.unmodifiable(figures);

  static final nothing = LibraryTrip();

  final List<StageSetId> stageSets;
  final List<FigureId> figures;
}

/// The door from "Build from your library" into the library and back (plan story-types-b-c,
/// Decision 10): opens the library in its trip form ("Back to my story", "Add to my story")
/// and completes with what was collected when the family goes back. The story maker defines
/// it; the app shell implements it with the library screen ([visitLibraryOverrides]), so the
/// library knows nothing of the writer and `writing` nothing of the library's screens. The
/// maker stays below on the navigation stack, so its session lives through the trip.
typedef VisitLibrary = Future<LibraryTrip> Function(BuildContext context);

/// The door the maker uses; null until the app shell wires one (the maker then offers no
/// trip: nothing to fail).
final visitLibraryProvider = Provider<VisitLibrary?>((ref) => null);

/// The override that wires [visit] into the module (the composition root's
/// `lib/app/library_trip_wiring.dart`).
List<Override> visitLibraryOverrides(VisitLibrary visit) =>
    [visitLibraryProvider.overrideWithValue(visit)];
