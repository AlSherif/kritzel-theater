// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/stories/stories.dart'
    show StoryStage, lookVocabularyOverridesFrom, storyStageOverrides;
import '../features/theater/theater.dart'
    show TheaterLookVocabulary, TheaterStoryStage;

/// Wires the stage `stories`' screens open shows on (ADR-0023): the theater's Play, Play
/// through and Try on stage ([TheaterStoryStage]) behind `stories`' `StoryStage` port, so
/// `stories` doesn't use `theater`; [stage] another theater (a test's, with a held voice). It
/// also wires the theater's look definitions as the writer's `LookVocabulary`
/// ([TheaterLookVocabulary.of], plan scene-looks; review "One-tap story" E8): on the theater's
/// look catalog provider, the one way to them, so the writer and the stage read the same
/// definitions (review "Lighting & looks", F5). Part of `appOverrides()`.
List<Override> stageOverrides({StoryStage stage = const TheaterStoryStage()}) =>
    [
      ...storyStageOverrides(stage),
      ...lookVocabularyOverridesFrom(TheaterLookVocabulary.of),
    ];
