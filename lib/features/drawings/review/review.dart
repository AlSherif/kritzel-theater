// SPDX-License-Identifier: AGPL-3.0-or-later

/// `review`, a part of `drawings`: finding and reviewing figures: the segmenter, the review and its cut-outs, the cut assist.
///
/// The entry the other parts of `drawings` use (the module's own public entry is `drawings.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/drawings.md, "Structure (level 2)".
library;

export 'presentation/drawing_figure_chooser.dart' show DrawingFigureChooser;
export 'presentation/review_controller.dart' show ReviewMode;
export 'presentation/review_providers.dart' show figureProposalsProvider;
export 'presentation/review_screen.dart' show FigureReviewScreen;
