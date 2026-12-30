// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories_model.dart' as script
    show StoryMood, StoryStyle;

import '../../effects/effects.dart' show EffectMood, EffectStyle;

// The theater's twins of the script's enums (review "Lighting & looks", F8): each an
// exhaustive `switch` without a default, so a value added on the script's side fails the
// theater's build, not the show. `theater_game.dart` plays the mood and the style through them
// (the effects resolve by their ids: `effect_plays.dart`); the lighting steps' twins are the part
// `lighting`'s (`lighting/presentation/light_twins.dart`, plan lighting-part);
// test/features/theater/stage/twin_enums_test.dart maps every value.

/// The effects' pace and colours for the story's [mood].
EffectMood effectMoodOf(script.StoryMood mood) => switch (mood) {
      script.StoryMood.calm => EffectMood.calm,
      script.StoryMood.cheerful => EffectMood.cheerful,
      script.StoryMood.exciting => EffectMood.exciting,
      script.StoryMood.spookyButKind => EffectMood.spookyButKind,
    };

/// The effects' look for the story's [style].
EffectStyle effectStyleOf(script.StoryStyle style) => switch (style) {
      script.StoryStyle.paper => EffectStyle.paper,
      script.StoryStyle.crayon => EffectStyle.crayon,
    };

/// The story's style the effects play in ([style]'s way back).
script.StoryStyle storyStyleOf(EffectStyle style) => switch (style) {
      EffectStyle.paper => script.StoryStyle.paper,
      EffectStyle.crayon => script.StoryStyle.crayon,
    };
