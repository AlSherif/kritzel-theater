// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `components` of the module `themes` (ADR-0031, plan theme-components): the scope that
/// carries the family's preset, the Material theme built from it, the three themes' shape
/// languages and the design system's components (section 9), which screens are built from.
/// Uses `media` and `definitions`.
library;

export 'domain/contrast.dart' show contrastRatio, relativeLuminance;
export 'domain/icon_id.dart' show IconId, KIcons;
export 'domain/icon_library.dart'
    show IconForm, IconLibrary, IconDrawing, LogoDefinition;
export 'presentation/basics.dart'
    show
        PaperGround,
        ScreenHeading,
        KritzelButton,
        IconAction,
        PaperCard,
        PaperRow,
        PaperSection,
        ParentPage,
        PaperScreen,
        PaperNote,
        DrawnTile,
        DrawnTabs;
export 'presentation/captions.dart'
    show
        CaptionPlate,
        SpeechBubbleFrame,
        CaptionColours,
        CaptionFill,
        captionTextStyleOf,
        captionSizeFactorOf,
        captionOutlineShare;
export 'presentation/count_badge.dart' show CountBadge;
export 'presentation/cut_out_frame.dart' show CutOutFrame;
export 'presentation/find_bar.dart' show FindBar, FindValues, NothingFound;
export 'presentation/finding.dart'
    show
        FilterBar,
        SortButton,
        FilterMark,
        FilterMarks,
        FilterSheet,
        showFilterSheet,
        SortChoice,
        showSortDialog,
        PickBar;
export 'presentation/kritzel_look.dart' show KritzelLook;
export 'presentation/leave_dialog.dart' show LeaveChoice, askToLeave;
export 'presentation/notes.dart' show showNote, hideNote;
export 'presentation/kritzel_theme_scope.dart'
    show
        KritzelThemeScope,
        LookScope,
        ParentAreaScope,
        ComponentScale,
        componentScaleOf,
        iconLibraryProvider,
        kritzelRouteObserver;
export 'presentation/preset_look_scope.dart' show PresetLookScope;
export 'presentation/material_glyphs.dart'
    show materialGlyphFor, hasMaterialGlyph, unknownGlyph;
export 'presentation/overlay_marks.dart'
    show OverlayColours, overlayColoursOf, OverlayMark, StickerPiece;
export 'presentation/pages.dart' show ItemPage, LinkTile, RelationRow, StepRow;
export 'presentation/parts.dart' show DrawnLine, Pressable, ReadingLabel;
export 'presentation/tile_wrap.dart' show TileWrap;
export 'presentation/waiting_mark.dart' show Redrawing, WaitingMark;
export 'presentation/shapes/shape_language.dart' show ShapeLanguage;
export 'presentation/specs.dart'
    show
        ActionRank,
        ActionSpec,
        TabSpec,
        ChoiceSpec,
        FilterGroupSpec,
        StepStatus,
        WrittenSize,
        SurfaceKind,
        CutOutEdge,
        CaptionTone;
export 'presentation/surfaces.dart'
    show
        showPaperSheet,
        showPaperDialog,
        PaperDialog,
        ActionsRowOrColumn,
        lookIsStill,
        sheetIsSidePanel;
export 'presentation/theme_data.dart' show themeDataFor, LookColours;
export 'presentation/themed_route.dart'
    show
        themedRoute,
        ThemedPageRoute,
        ScreenChanges,
        LookPageTransitionsBuilder;
export 'presentation/visit_pace.dart' show VisitLog, VisitPace;
export 'presentation/written_text.dart' show WrittenText, DrawnIcon, DrawnLogo;
