// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/stories/stories.dart' show StoryStage, storyStageOverrides;
import '../features/theater/theater.dart' show TheaterStoryStage;

/// Wires the stage `stories`' screens open shows on (ADR-0023): the theater's Play, Play
/// through and Try on stage ([TheaterStoryStage]) behind `stories`' `StoryStage` port, so
/// `stories` doesn't use `theater`; [stage] another theater (a test's, with a held voice). Part
/// of `appOverrides()`.
List<Override> stageOverrides({StoryStage stage = const TheaterStoryStage()}) =>
    storyStageOverrides(stage);
