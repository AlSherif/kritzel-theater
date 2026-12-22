// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/stories/stories.dart' show StoryStage;
import '../features/theater/theater.dart' show TheaterStoryStage;
import 'editor_wiring.dart';
import 'library_trip_wiring.dart';
import 'stage_wiring.dart';
import 'usage_wiring.dart';

/// Every port the composition root wires between the modules (review D6), in one place that
/// later batches extend: "where is this used" ([usageOverrides]), the stage `stories`' screens
/// play on and the theater's looks the writer may name ([stageOverrides]; a test may pass its
/// own [stage], e.g. a theater with a held voice), the story editor they open ([editorOverrides]) and the story maker's trip into the
/// library ([libraryTripOverrides], plan story-types-b-c). Applied by `lib/main.dart`'s
/// scope and by every integration test that starts the app, through
/// `integration_test/support/start_app.dart` (review E5; `test/architecture/integration_app_guard_test.dart`
/// checks it); `test/app/app_overrides_test.dart`
/// checks that each port provider resolves to a wired implementation. A port left unwired
/// fails safe: its default refuses (a delete doesn't go ahead, a stage throws).
List<Override> appOverrides({StoryStage stage = const TheaterStoryStage()}) => [
      ...usageOverrides(),
      ...stageOverrides(stage: stage),
      ...editorOverrides(),
      ...libraryTripOverrides(),
    ];
