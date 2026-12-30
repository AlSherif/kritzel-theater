// SPDX-License-Identifier: AGPL-3.0-or-later

/// The module `themes` (ADR-0031): how the app looks, for whom, and paints it. The look's
/// definitions (presets, themes, media), the family's choice, the rules of pace, first visit and
/// the graphite variant, the bundled fonts with their licences, and the painter (`media`): a
/// shape, an icon, a written text or a paper piece in a medium, finished or drawing in, and the
/// components (`components`): the scope at the app's root with the Material theme built from
/// the preset, the themes' shape languages and what screens are built from (design system
/// section 9), and choosing the look (`settings`, plan look-setting): the first-start question
/// and the settings section "Look".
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
        LookMemory,
        LookMemoryStore,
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
        lookMemoryStoreProvider,
        initialLookMemoryProvider,
        LookMemoryNotifier,
        lookMemoryProvider,
        // the sounds
        SoundId,
        InterfaceSounds,
        SilentSounds,
        LookEvent,
        EventSounds,
        SoundMap,
        interfaceSoundsProvider,
        soundMapProvider,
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
        SlowDeviceRule,
        WrittenFit,
        fitWritten;
export 'components/components.dart'
    show
        // the scope and the Material bridge
        KritzelThemeScope,
        KritzelLook,
        LookScope,
        ParentAreaScope,
        PresetLookScope,
        ComponentScale,
        componentScaleOf,
        iconLibraryProvider,
        themeDataFor,
        // motion: the visits and the screen changes
        kritzelRouteObserver,
        VisitLog,
        VisitPace,
        themedRoute,
        ThemedPageRoute,
        ScreenChanges,
        LookPageTransitionsBuilder,
        LookColours,
        contrastRatio,
        relativeLuminance,
        ShapeLanguage,
        // text, icons, logo
        WrittenText,
        WrittenSize,
        ScreenHeading,
        ReadingLabel,
        DrawnIcon,
        DrawnLogo,
        IconId,
        KIcons,
        IconLibrary,
        IconForm,
        IconDrawing,
        LogoDefinition,
        materialGlyphFor,
        hasMaterialGlyph,
        unknownGlyph,
        // actions, tiles, tabs, surfaces
        PaperGround,
        KritzelButton,
        IconAction,
        PaperCard,
        LinkTile,
        PaperScreen,
        PaperNote,
        OverlayColours,
        overlayColoursOf,
        OverlayMark,
        StickerPiece,
        lookIsStill,
        ActionRank,
        ActionSpec,
        ActionsRowOrColumn,
        DrawnTile,
        DrawnTabs,
        TabSpec,
        SurfaceKind,
        showPaperSheet,
        showPaperDialog,
        PaperDialog,
        sheetIsSidePanel,
        LeaveChoice,
        askToLeave,
        showNote,
        hideNote,
        CutOutFrame,
        CutOutEdge,
        // finding and pages
        FilterBar,
        FindBar,
        FindValues,
        NothingFound,
        SortButton,
        FilterSheet,
        showFilterSheet,
        SortChoice,
        showSortDialog,
        FilterMark,
        FilterMarks,
        ChoiceSpec,
        FilterGroupSpec,
        CountBadge,
        PickBar,
        ItemPage,
        RelationRow,
        StepRow,
        StepStatus,
        // captions
        CaptionPlate,
        SpeechBubbleFrame,
        CaptionTone,
        CaptionColours,
        CaptionFill,
        captionTextStyleOf,
        captionSizeFactorOf,
        captionOutlineShare;
export 'settings/settings.dart' show LookFirstStart, LookSettingsSection;
