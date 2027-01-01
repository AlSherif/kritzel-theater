// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings_model.dart'
    show DrawingId, Figure, FigureId;

import 'stage_set.dart';

/// The pictures [stageSet] comes from: those the background plates of its screens were cut from
/// ([figures]: the library's figures with the plates, by id), in the screens' order.
Set<DrawingId> picturesOfStageSet(
        StageSet stageSet, Map<FigureId, Figure> figures) =>
    {
      for (final screen in stageSet.screens)
        if (screen.base case PlateScreenBase(:final plate))
          if (figures[FigureId(plate.id)]?.drawing case final picture?) picture,
    };

/// Which of [stageSets] show [picture] ([picturesOfStageSet]). Kept in order.
List<StageSet> stageSetsShowing(DrawingId picture, Iterable<StageSet> stageSets,
        Map<FigureId, Figure> figures) =>
    [
      for (final set in stageSets)
        if (picturesOfStageSet(set, figures).contains(picture)) set,
    ];
