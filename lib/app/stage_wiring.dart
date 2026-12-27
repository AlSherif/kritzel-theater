// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/ai_access/ai_access.dart' show currentAudienceProvider;
import '../features/stories/stories.dart'
    show
        StoryAudience,
        StoryStage,
        lookVocabularyOverridesFrom,
        storyStageOverrides;
import '../features/theater/theater.dart'
    show TheaterLookVocabulary, TheaterStoryStage, showAudienceProvider;

/// Wires the stage `stories`' screens open shows on (ADR-0023): the theater's Play, Play
/// through and Try on stage ([TheaterStoryStage]) behind `stories`' `StoryStage` port, so
/// `stories` doesn't use `theater`; [stage] another theater (a test's, with a held voice). It
/// also wires the theater's look definitions as the writer's `LookVocabulary`
/// ([TheaterLookVocabulary.of], plan scene-looks; review "One-tap story" E8): on the theater's
/// look catalog provider, the one way to them, so the writer and the stage read the same
/// definitions (review "Lighting & looks", F5). And it tells the theater whom a show without a
/// story plays for (the owner, 2026-12-27): the family's setting "Who are the stories for?" of
/// `ai_access`, read when the show opens, with the id as it is stored, so the stage gives an id
/// it doesn't know its soft answer; a setting that can't be read (`AudienceRules.unread`, an id
/// no version knows, or a failed read) plays soft, too.
/// Part of `appOverrides()`.
List<Override> stageOverrides({StoryStage stage = const TheaterStoryStage()}) =>
    [
      ...storyStageOverrides(stage),
      ...lookVocabularyOverridesFrom(TheaterLookVocabulary.of),
      showAudienceProvider.overrideWith((ref) => () async {
            try {
              final rules = await ref.read(currentAudienceProvider.future);
              return StoryAudience(rules.chosen.id);
            } on Object {
              return StoryAudience.little;
            }
          }),
    ];
