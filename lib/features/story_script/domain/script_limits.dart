// SPDX-License-Identifier: AGPL-3.0-or-later

import 'story_script.dart';

/// Hard caps for a story (FIRST_DRAFT.md, Q8): small stories, cheap to generate, easy to watch.
abstract final class ScriptLimits {
  static const int minScenes = 1;
  static const int maxScenes = 3;
  static const int maxCharacters = 4;

  /// Target length range. Checked once timeline steps exist (M1).
  static const Duration minLength = Duration(seconds: 30);
  static const Duration maxLength = Duration(seconds: 90);
}

enum LimitViolation { noScenes, tooManyScenes, tooManyCharacters }

/// Returns every cap the [script] breaks; an empty list means it is within the limits.
List<LimitViolation> checkLimits(StoryScript script) => [
      if (script.scenes.length < ScriptLimits.minScenes)
        LimitViolation.noScenes,
      if (script.scenes.length > ScriptLimits.maxScenes)
        LimitViolation.tooManyScenes,
      if (script.cast.length > ScriptLimits.maxCharacters)
        LimitViolation.tooManyCharacters,
    ];
