// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories_model.dart' as script
    show StoryMood;

import '../../effects/effects.dart' show EffectMood;

// The theater's twins of the script's enums (review "Lighting & looks", F8): each an
// exhaustive `switch` without a default, so a value added on the script's side fails the
// theater's build, not the show. `theater_game.dart` plays the mood through them (the effects
// resolve by their ids: `effect_plays.dart`; the story's `style` is no longer read, plan
// effect-looks); the lighting steps' twins are the part `lighting`'s
// (`lighting/presentation/light_twins.dart`, plan lighting-part);
// test/features/theater/stage/twin_enums_test.dart maps every value.

/// The effects' pace and colours for the story's [mood].
EffectMood effectMoodOf(script.StoryMood mood) => switch (mood) {
      script.StoryMood.calm => EffectMood.calm,
      script.StoryMood.cheerful => EffectMood.cheerful,
      script.StoryMood.exciting => EffectMood.exciting,
      script.StoryMood.spookyButKind => EffectMood.spookyButKind,
    };
