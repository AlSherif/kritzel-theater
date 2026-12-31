// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings_model.dart'
    show DrawingId, Figure, FigureId;

import 'stage_set.dart';

/// Which of [stageSets] show [picture]: those with a screen whose base is a background plate
/// cut from it ([figures]: the library's figures with the plates, by id). Kept in order.
List<StageSet> stageSetsShowing(DrawingId picture, Iterable<StageSet> stageSets,
        Map<FigureId, Figure> figures) =>
    [
      for (final set in stageSets)
        if (set.screens.any((screen) => switch (screen.base) {
              PlateScreenBase(:final plate) =>
                figures[FigureId(plate.id)]?.drawing == picture,
              _ => false,
            }))
          set,
    ];
