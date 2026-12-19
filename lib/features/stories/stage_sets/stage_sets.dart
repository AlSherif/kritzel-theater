// SPDX-License-Identifier: AGPL-3.0-or-later

/// `stage_sets`, a part of `stories` (ADR-0018): the stage sets the family builds and keeps to
/// play stories in: the model, the store (`StageSetLibrary` on `stories.sqlite`, whose database
/// this part holds), flat images, plates, the play-through, drafts from the AI scan, the stage
/// set AI, the editor, the Stage sets tab and "try on stage". The bottom part: it uses no other
/// part.
///
/// The entry the other parts of `stories` use (the module's own public entry is `stories.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/stories.md, "Structure (level 2)".
library;

export 'domain/stage_set.dart'
    show
        PaperScreenBase,
        PlacedFigure,
        PlateScreenBase,
        ScreenBase,
        ScreenDirection,
        ScreenId,
        ScreenWay,
        StageRole,
        StageScreen,
        StageSet,
        StageSetId,
        StageSetLimits;
export 'domain/screen_refs.dart' show screenOfRef, screenRefOf;
export 'domain/stage_set_flats.dart' show StageSetFlats;
export 'domain/stage_set_library.dart' show FlatId, StageSetLibrary;
export 'presentation/stage_sets_providers.dart'
    show
        stageSetFlatsProvider,
        stageSetLibraryProvider,
        stageSetUsageProvider,
        storiesDatabaseProvider;
export 'presentation/stage_theater_images.dart' show StageTheaterImages;
