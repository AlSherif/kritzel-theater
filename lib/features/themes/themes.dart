// SPDX-License-Identifier: AGPL-3.0-or-later

/// The module `themes` (ADR-0031): how the app looks, for whom, and paints it. The look's
/// definitions (presets, themes, media), the family's choice, the rules of pace, first visit and
/// the graphite variant, the bundled fonts with their licences, and the painter (`media`): a
/// shape, an icon, a written text or a paper piece in a medium, finished or drawing in. The
/// components (`components`) and the settings (`settings`) follow in the batch "Themes & design".
///
/// Only `presentation/` code and the app shell import this module: a module's `domain/` and
/// `data/` never do (guard `test/architecture/themes_use_guard_test.dart`). See
/// docs/modules/themes.md.
library;

export 'definitions/definitions.dart'
    show
        // the model
        PresetId,
        LookPreset,
        ThemeShapes,
        ThemeDefinition,
        MediumRenderer,
        MediumDefinition,
        DefinitionProblem,
        LookCatalog,
        builtInKidsPreset,
        LookSource,
        // the choice
        GraphiteUse,
        LookChoice,
        LookChoiceStore,
        // the rules
        DrawnThing,
        Pace,
        LookTimes,
        paceFor,
        paceOf,
        WritingPlan,
        writingSeconds,
        fitWriting,
        GraphiteVariant,
        ScreenVisit,
        ScreenVisits,
        graphiteVariantFor,
        // the providers
        lookSourceProvider,
        lookCatalogProvider,
        lookChoiceStoreProvider,
        initialLookChoiceProvider,
        LookChoiceNotifier,
        lookChoiceProvider,
        currentPresetProvider,
        // the licences
        registerThemeLicences;
export 'media/media.dart'
    show
        // what is painted and how
        Drawable,
        PathPart,
        DrawablePath,
        DrawableText,
        WritingAlign,
        ColourBy,
        DrawablePaper,
        PaperCut,
        PaperSide,
        DrawStyle,
        DrawIn,
        IconPathReading,
        readIconPath,
        // the widget, the scope and the cache
        DrawnBox,
        drawPaceOf,
        writtenSize,
        PictureCacheScope,
        MediaHost,
        PictureCache,
        PictureKey,
        MediaResources,
        PaperTooth,
        PenFont,
        PenFonts,
        PenGlyph,
        SlowDeviceRule;
