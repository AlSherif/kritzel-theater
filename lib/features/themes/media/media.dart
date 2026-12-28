// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `media` of the module `themes` (ADR-0031, plan media-painter): the painter. It paints
/// an element (a shape or icon by its path data, a written text, a paper piece) in a medium,
/// finished or drawing in at a pace: seeded noise and the paper's tooth, one renderer per
/// medium (finger paint, coloured pencil, graphite, neon), the pen fonts and their text layout
/// with pen lifts, a kept picture that grows stroke by stroke, the picture cache with its byte
/// budget and the fallback for slow devices. Uses `definitions`.
library;

export 'domain/drawable.dart'
    show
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
        DrawIn;
export 'domain/icon_path_format.dart' show IconPathReading, readIconPath;
export 'domain/pen_font.dart' show PenFont, PenFonts, PenGlyph;
export 'domain/seeded.dart' show hashText, mixSeed;
export 'domain/slow_device_rule.dart' show SlowDeviceRule;
export 'presentation/drawn_box.dart' show DrawnBox, drawPaceOf, writtenSize;
export 'presentation/media_resources.dart' show MediaResources;
export 'presentation/picture_cache.dart' show PictureCache, PictureKey;
export 'presentation/picture_cache_scope.dart'
    show PictureCacheScope, MediaHost;
export 'presentation/tooth.dart' show PaperTooth;
export 'presentation/written_fit.dart' show WrittenFit, fitWritten;
