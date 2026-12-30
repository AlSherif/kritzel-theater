// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/stories/stories.dart' show StoryStage;
import '../features/theater/theater.dart' show TheaterStoryStage;
import 'editor_wiring.dart';
import 'item_links.dart';
import 'library_trip_wiring.dart';
import 'look_sound_wiring.dart';
import 'made_together_wiring.dart';
import 'one_tap_wiring.dart';
import 'stage_wiring.dart';
import 'store_build.dart';
import 'usage_wiring.dart';

/// Every port the composition root wires between the modules (review D6), in one place that
/// later batches extend: "where is this used" ([usageOverrides]), the stage `stories`' screens
/// play on and the theater's looks the writer may name ([stageOverrides]; a test may pass its
/// own [stage], e.g. a theater with a held voice), the story editor they open ([editorOverrides]), the story maker's trip into the
/// library ([libraryTripOverrides], plan story-types-b-c), the look's sounds on `audio`'s quiet
/// playback under the one sound focus ([lookSoundOverrides], plan motion-and-sound), the doors
/// between the things' pages ([itemLinksOverrides], ADR-0033), "Story in one tap" from a
/// picture, a stage set and the library's pickers ([oneTapOverrides], plan
/// one-tap-from-anywhere), the doors into "Made together" from the things' pages and the end of
/// a show ([madeTogetherOverrides], plan made-together) and, only for a store build
/// ([StoreBuild.hasStoreServices], plan build-flavours), the store-only adapters [storeWiring]
/// that `lib/main.dart` passes from `lib/app/store_wiring.dart` (this file never imports it: the
/// F-Droid build reaches this file); the build itself as [storeBuildProvider]. Applied by both entry points through `runKritzelTheater` and by every integration test that starts the app, through
/// `integration_test/support/start_app.dart` (review E5; `test/architecture/integration_app_guard_test.dart`
/// checks it); `test/app/app_overrides_test.dart`
/// checks that each port provider resolves to a wired implementation. A port left unwired
/// fails safe: its default refuses (a delete doesn't go ahead, a stage throws).
List<Override> appOverrides({
  required StoreBuild storeBuild,
  List<Override> storeWiring = const [],
  StoryStage stage = const TheaterStoryStage(),
}) =>
    [
      storeBuildProvider.overrideWithValue(storeBuild),
      ...usageOverrides(),
      ...stageOverrides(stage: stage),
      ...editorOverrides(),
      ...libraryTripOverrides(),
      ...lookSoundOverrides(),
      ...itemLinksOverrides(),
      ...oneTapOverrides(),
      ...madeTogetherOverrides(),
      if (storeBuild.hasStoreServices) ...storeWiring,
    ];
