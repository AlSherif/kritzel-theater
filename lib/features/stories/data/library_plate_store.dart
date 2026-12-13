// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';

import '../domain/stage_set_plates.dart';

/// [PlateStore] on the drawings library: a figure whose plate recipe is [ChosenRemoved].
final class LibraryPlateStore implements PlateStore {
  LibraryPlateStore(this._library);

  final DrawingLibrary _library;

  @override
  Future<bool> isChosenPlate(String figureId) async =>
      (await _library.figure(FigureId(figureId)))?.plate is ChosenRemoved;

  @override
  Future<void> deletePlate(String figureId) =>
      _library.deleteFigure(FigureId(figureId));
}
