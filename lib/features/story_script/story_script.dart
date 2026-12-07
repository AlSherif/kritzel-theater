// SPDX-License-Identifier: AGPL-3.0-or-later

/// story_script: the story script model and its validation, shared by story writing, editing and
/// the theater. Pure Dart, no Flutter, no wire format. See docs/modules/story_script.md and ADR-0003.
library;

export 'domain/script_limits.dart'
    show LimitViolation, ScriptLimits, checkLimits;
export 'domain/story_script.dart'
    show CastMember, FigureRef, Scene, StoryScript;
