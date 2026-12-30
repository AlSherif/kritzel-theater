// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `scanning` of `drawings`: the use case that finds the figures of a
/// picture ([FindFigures]) with its run and results, without the scan screens, the scanner and the
/// providers, for the module's model entry `drawings_model.dart` (plan module-model-entries).
/// `scripts/check_boundaries.py` checks that it exports only `domain/` files.
library;

export 'domain/find_figures_use_case.dart'
    show
        Analysed,
        AnalysisFailed,
        Analysing,
        Cutting,
        FiguresFound,
        FiguresSaved,
        FindFailed,
        FindFigures,
        FindFiguresRun,
        FindingParts,
        FindStopped,
        PartsFound;
