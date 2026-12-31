// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model of the part `captions`: a spoken line on screen ([Caption]) and how a family has
/// it shown, for the domain and data code of `stage` (its `StagePort` shows captions, its
/// preferences keep the styles).
library;

export 'domain/caption.dart' show Caption;
export 'domain/caption_style.dart' show CaptionBackground, CaptionStyle;
