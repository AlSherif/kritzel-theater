// SPDX-License-Identifier: AGPL-3.0-or-later

/// `performance`, a part of `theater` (ADR-0023): the shows the family starts. The screens
/// Play (a stored story), Try on stage and a stage set's Play through, the theater's side of
/// `stories`' `StoryStage` port (`TheaterStoryStage`), the images the stage reads from
/// `drawings` and `stories` (`StageTheaterImages`) and the pure builders of the automatic shows
/// (`domain/`). Uses `stage` and `effects`; nothing in the theater uses it.
///
/// The entry for the module's public entry `theater.dart` and later parts (the module's own
/// public entry is `theater.dart`; `scripts/check_boundaries.py` enforces both). See
/// docs/modules/theater.md, "Structure (level 2)".
library;

export 'presentation/show_choice.dart'
    show ImageShow, PaperShow, ShowChoice, StageSetShow;
export 'presentation/show_end_doors.dart'
    show ShowEndDoors, showEndDoorsProvider;
export 'presentation/theater_story_stage.dart' show TheaterStoryStage;
export 'presentation/try_on_stage_screen.dart' show TryOnStageScreen;
