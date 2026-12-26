// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';

import '../domain/stage_set.dart';
import '../domain/stage_set_flats.dart';

/// [FlatPainter] on the drawings module's [FlatImages] (ADR-0015): a `FigureRef` names the
/// drawings `FigureId` with the same string.
final class LibraryFlatPainter implements FlatPainter {
  const LibraryFlatPainter(this._images);

  final FlatImages _images;

  @override
  Future<String> stamp(FlatRecipe recipe) => _images.stamp(
        plate: switch (recipe.base) {
          PlateScreenBase(:final plate) => FigureId(plate.id),
          PaperScreenBase() => null,
        },
        figures: [for (final f in recipe.figures) FigureId(f.figure.id)],
      );

  @override
  Future<PictureArea?> pictureArea(FlatRecipe recipe) async =>
      switch (recipe.base) {
        PlateScreenBase(:final plate) =>
          await _images.plateArea(FigureId(plate.id)),
        PaperScreenBase() => null,
      };

  @override
  Future<Uint8List> paint(FlatRecipe recipe) => _images.render(
        fill: switch (recipe.base) {
          PaperScreenBase(:final fill) => layoutFill(fill),
          PlateScreenBase() => null,
        },
        plate: switch (recipe.base) {
          PlateScreenBase(:final plate) => FigureId(plate.id),
          PaperScreenBase() => null,
        },
        items: [
          for (final f in recipe.figures)
            (
              figure: FigureId(f.figure.id),
              x: f.x,
              y: f.y,
              scale: f.scale,
              facing: f.facing == Facing.left
                  ? StageFacing.left
                  : StageFacing.right,
            ),
        ],
      );
}

/// A script fill as the drawings module's layout fill.
LayoutFill layoutFill(Fill fill) => switch (fill) {
      SolidFill(:final argb) => SolidLayoutFill(argb),
      GradientFill(:final topArgb, :final bottomArgb) =>
        GradientLayoutFill(topArgb: topArgb, bottomArgb: bottomArgb),
    };

/// A drawings layout fill as the script's fill.
Fill scriptFill(LayoutFill fill) => switch (fill) {
      SolidLayoutFill(:final argb) => SolidFill(argb),
      GradientLayoutFill(:final topArgb, :final bottomArgb) =>
        GradientFill(topArgb: topArgb, bottomArgb: bottomArgb),
    };
