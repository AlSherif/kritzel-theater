// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `particles` of `theater` (plan effect-forms): how a field of
/// particles is described, as pure values, for the recipes in `weather`'s `domain/`. A domain
/// file's whole import closure stays free of Flutter and Flame (ADR-0023, ADR-0041); trimmed to
/// what the other parts import (guard `test/architecture/theater_entries_test.dart`).
library;

export 'domain/lit_paper.dart' show PaperPiece, PaperRecipe;
export 'domain/lit_recipe.dart'
    show LitBlend, LitKind, LitLayer, LitRecipe, PuffLook;
