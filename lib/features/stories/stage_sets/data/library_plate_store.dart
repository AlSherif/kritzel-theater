// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';

import '../domain/stage_set_plates.dart';

/// [PlateStore] on the drawings library: a figure whose plate recipe is [ChosenRemoved], read
/// through the [FigureCatalog] and deleted through [BackgroundPlates.deletePlate].
final class LibraryPlateStore implements PlateStore {
  LibraryPlateStore(this._catalog, this._plates);

  final FigureCatalog _catalog;
  final BackgroundPlates _plates;

  @override
  Future<bool> isChosenPlate(String figureId) async =>
      (await _catalog.figure(FigureId(figureId)))?.plate is ChosenRemoved;

  @override
  Future<void> deletePlate(String figureId) =>
      _plates.deletePlate(FigureId(figureId));
}
