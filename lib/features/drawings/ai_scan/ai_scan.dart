// SPDX-License-Identifier: AGPL-3.0-or-later

/// `ai_scan`, a part of `drawings`: the AI scan of a drawing and the parts of a figure (ADR-0017): the `DrawingAnalyzer` port and its adapter on `ai_access`, the runs, the results pager and the field widgets.
///
/// The entry the other parts of `drawings` use (the module's own public entry is `drawings.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/drawings.md, "Structure (level 2)".
library;

export 'domain/drawing_analyzer.dart'
    show canAssessFigure, canFindParts, DrawingAnalyzer;
export 'domain/reassess_figure_use_case.dart' show Reassessed;
export 'presentation/ai_results_pager.dart' show AiResultsPager;
export 'presentation/ai_scan_providers.dart'
    show analyzeDrawingProvider, drawingAnalyzerProvider, findPartsProvider;
export 'presentation/ai_scan_run.dart' show AiScanRun;
export 'presentation/ai_scan_widgets.dart'
    show aiFoundToCut, AiScanProgress, checkAiResults;
export 'presentation/figure_assessment_widgets.dart' show askAgainWithAi;
export 'presentation/ai_labels.dart'
    show sizeClassLabel, tagCategoryLabel, tagWordLabel;
export 'presentation/figure_fields.dart' show FigureFields, colourWordLabel;
export 'presentation/figure_parts_widgets.dart' show findPartsWithAi;
