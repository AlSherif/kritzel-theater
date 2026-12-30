// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings_model.dart'
    show FigureCatalog, FigureId;

import 'stage_set.dart';

/// How big a figure is in its own world (the AI scan's size class, plan stage-set-drafts
/// Decision 3): a mouse starts smaller than a house even when both were drawn the same size
/// (owner, 2026-12-15).
enum StartSize { tiny, small, medium, large, huge }

/// The height a figure of each [StartSize] starts at when placed from the figure chooser, as a
/// share of the stage height.
const startHeightShares = {
  StartSize.tiny: 0.12,
  StartSize.small: 0.22,
  StartSize.medium: 0.35,
  StartSize.large: 0.55,
  StartSize.huge: 0.8,
};

/// The scale a figure placed from the chooser starts at: [size]'s height share over the base
/// figure height ([baseHeightShare], the share of the stage height a figure at scale 1 is
/// tall), clamped to the range of a [live] or a painted figure ([PlacedFigure.scaleRange]); 1
/// (today's default) without a size.
double startScale(StartSize? size,
    {required double baseHeightShare, required bool live}) {
  if (size == null) return 1;
  final (min, max) = PlacedFigure.scaleRange(live);
  return (startHeightShares[size]! / baseHeightShare).clamp(min, max);
}

/// The [StartSize] of the AI scan's size class named [sizeClass] (`drawings`' `SizeClass` has the
/// same five names; a test checks it); null without one or for a name this version doesn't know.
StartSize? startSizeOf(String? sizeClass) =>
    sizeClass == null ? null : StartSize.values.asNameMap()[sizeClass];

/// The scale a figure placed from the figure chooser starts at (plan stage-set-drafts, Decision
/// 3): a background [plate] at 1, any other figure at its size class's start scale
/// ([startSizeOf], [startScale]; 1 without one).
double placedStartScale(
        {required bool plate,
        required String? sizeClass,
        required double baseHeightShare,
        required bool live}) =>
    plate
        ? 1
        : startScale(startSizeOf(sizeClass),
            baseHeightShare: baseHeightShare, live: live);

/// The library ids of [parts] whose AI scan's size class is `huge` (read through [figures]);
/// one whose description can't be read counts as not huge. Shared by the use cases that balance
/// figures and the sample pack's builder (review "Lights & stage" H7).
Future<Set<FigureId>> hugeFigures(
    FigureCatalog figures, List<PlacedFigure> parts) async {
  final huge = <FigureId>{};
  for (final part in parts) {
    final id = FigureId(part.figure.id);
    try {
      final size =
          (await figures.figureMetadata(id))?.description?.sizeClass?.name;
      if (startSizeOf(size) == StartSize.huge) huge.add(id);
    } on Object {
      // Not huge.
    }
  }
  return huge;
}
