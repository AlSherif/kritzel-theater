// SPDX-License-Identifier: AGPL-3.0-or-later

/// `captions`, a part of `theater` (ADR-0023, ADR-0043): the line being spoken, as a subtitle or
/// a speech bubble. The rules (tone, place, tail, pages), the overlay that measures and lays
/// them out ([CaptionOverlay]), the facts it reads of the stage ([CaptionFacts], which `stage`
/// gathers from its figures) and the dress port ([StageDress]) that draws the captions and the
/// frame around the stage. It uses `effects` (the stage's measures and a scene's look) and
/// knows no figure, game or screen; `stage` builds the overlay and draws its frame through the
/// same port.
///
/// The entry the other parts of `theater` use; `scripts/check_boundaries.py` enforces it. See
/// docs/modules/theater.md, "Structure (level 2)".
library;

export 'domain/caption.dart' show Caption;
export 'domain/caption_rules.dart' show CaptionLight, captionToneFor;
export 'domain/caption_style.dart'
    show CaptionBackground, CaptionStyle, captionFontOf;
export 'presentation/caption_facts.dart' show CaptionFacts;
export 'presentation/caption_overlay.dart'
    show CaptionLayout, CaptionLayoutHolder, CaptionOverlay;
export 'presentation/stage_dress.dart'
    show PlainStageDress, StageDress, StageMark, stageDressProvider;
