// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `stage_sets` of `stories`: the stage set domain types and rules of
/// `stage_sets.dart`, without its widgets, providers and store, for the domain and data code of
/// the other parts and for the module's model entry `stories_model.dart` (ADR-0040). Its whole
/// compile closure is pure Dart; `scripts/check_boundaries.py` checks that it exports only
/// `domain/` files.
library;

export 'domain/stage_set.dart'
    show
        PaperScreenBase,
        PlacedFigure,
        PlacedFigureId,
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
export 'domain/screen_lights.dart'
    show
        LightLookup,
        PlacedScreenCloud,
        PlacedScreenLight,
        PlateScreenCloud,
        PlateScreenLight,
        ScreenCloud,
        ScreenLight,
        screenClouds,
        screenLights;
export 'domain/picture_stage_sets.dart'
    show picturesOfStageSet, stageSetsShowing;
export 'domain/screen_refs.dart' show screenOfRef, screenRefOf;
export 'domain/stage_set_catalog.dart' show StageSetCatalog, StageSetShowImages;
export 'domain/stage_set_drafts.dart' show DraftHint, draftHintOf;
export 'domain/stage_set_flats.dart' show PictureArea, StageSetFlats;
export 'domain/stage_set_from_pictures_use_case.dart'
    show PlateChoice, PlateNotMade, StageSetFromPictures;
export 'domain/stage_set_library.dart' show FlatId, StageSetLibrary;
export 'domain/stage_set_show.dart'
    show ShowFigure, StageSetCasting, stageSetCasting;
