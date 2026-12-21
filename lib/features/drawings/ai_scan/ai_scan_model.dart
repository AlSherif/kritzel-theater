// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `ai_scan` of `drawings`: its domain types and use cases, without
/// its widgets and providers, for the domain code of the other parts (the one-tap chain in
/// `scanning`, plan one-tap-story). `scripts/check_boundaries.py` checks that this file exports
/// only `domain/` files.
library;

export 'domain/analyze_drawing_use_case.dart'
    show Analysed, AnalyzeDrawing, AnalyzeFailed, AnalyzeOutcome;
export 'domain/drawing_analyzer.dart'
    show
        AnalysisCost,
        AnalysisFailure,
        AnalysisInput,
        maxScanHintLength,
        oneTapPartsAsking,
        PartsAsking;
export 'domain/find_parts_use_case.dart'
    show ActorsParts, FindParts, PartsFailed, PartsOutcome, PartsStored;
