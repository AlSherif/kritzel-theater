// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `review` of `drawings`: its domain use case for finding and
/// saving a drawing's figures, without its widgets and providers, for the domain code of the
/// other parts (the one-tap chain in `scanning`, plan one-tap-story). `scripts/check_boundaries.py`
/// checks that this file exports only `domain/` files.
library;

export 'domain/figure_proposals_use_case.dart'
    show FigureProposals, PreparedDrawing, ReviewMode, SavedFigures;
