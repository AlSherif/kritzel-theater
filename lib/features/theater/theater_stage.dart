// SPDX-License-Identifier: AGPL-3.0-or-later

/// The theater's stage entry (ADR-0040): the stage alone, for a composition root that plays a
/// validated script on it ([TheaterScreen]) and fills its ports: the pictures ([TheaterImages]),
/// the recorded lines ([TheaterClips]) and the sound ([StageSound], [stageSoundProvider]); with
/// the styles a caller may pass and the stage's detail level. It exports only the seven stage
/// parts (`stage`, `captions`, `lighting`, `scene_look`, `effects`, `looks`, `weather`), never
/// `performance`, which loads a show from the family's library; so its whole compile closure
/// holds no adapter of another module (`test/architecture/stage_closure_guard_test.dart`).
///
/// Only code outside `lib/features` imports it (the app's composition root and a second one such
/// as the web stage); modules use the theater's public entry `theater.dart`
/// (`scripts/check_boundaries.py`, `rootEntries`).
library;

export 'effects/domain/stage_detail.dart' show StageDetail;
export 'looks/domain/look_catalog.dart' show LookCatalog;
export 'captions/domain/caption_style.dart'
    show CaptionBackground, CaptionStyle;
export 'stage/domain/stage_style.dart'
    show EffectsLook, SpeakerCueStyle, WeatherLooks;
export 'stage/domain/theater_clips.dart' show TheaterClips;
export 'stage/domain/theater_images.dart'
    show
        FigureImage,
        LayerCloud,
        LayerLight,
        LightWords,
        PlateCloud,
        PlateLight,
        SpriteBox,
        SpriteOrientation,
        SpriteView,
        StageCloud,
        StageLightSource,
        TheaterImages;
export 'stage/presentation/show_audience.dart'
    show ShowAudience, showAudienceProvider;
export 'captions/domain/caption_rules.dart' show CaptionLight;
export 'captions/presentation/stage_dress.dart'
    show
        CaptionInks,
        PlainStageDress,
        StageDress,
        StageMark,
        stageDressProvider;
export 'stage/presentation/stage_sound.dart'
    show StagePlayback, StageSound, stageSoundProvider;
export 'stage/presentation/theater_screen.dart'
    show ShowEndAction, TheaterProbe, TheaterScreen;
