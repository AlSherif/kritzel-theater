// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/stories/stories.dart' show storyStageOverrides;
import '../features/theater/theater.dart' show TheaterStoryStage;

/// Wires the stage `stories`' screens open shows on (ADR-0023): the theater's Play, Play
/// through and Try on stage ([TheaterStoryStage]) behind `stories`' `StoryStage` port, so
/// `stories` doesn't use `theater`. Applied by `lib/main.dart`'s scope and by the integration
/// tests that play from a `stories` screen, like `usageOverrides()`.
List<Override> stageOverrides() =>
    storyStageOverrides(const TheaterStoryStage());
