// SPDX-License-Identifier: AGPL-3.0-or-later

import 'stage_set_library.dart';

/// The background plates of the library as stories tidies them (implemented in `data/` over the
/// drawings library; ids are library figure ids).
abstract interface class PlateStore {
  /// Whether [figureId] is a background plate made on request (`ChosenRemoved`); false for an
  /// automatic plate, a cut-out or an unknown id.
  Future<bool> isChosenPlate(String figureId);

  /// Deletes the plate [figureId] from the library.
  Future<void> deletePlate(String figureId);
}

/// The lifetime rule of plates made for stage sets (ADR-0015, plan stage-set-from-image): a plate
/// made on request is deleted once nothing uses it, never the automatic plate (it goes only with
/// its drawing).
final class PlateTidier {
  PlateTidier(this._stageSets, this._plates);

  final StageSetLibrary _stageSets;
  final PlateStore _plates;

  /// Deletes those of [candidates] that are plates made on request and that neither a stored
  /// stage set ([StageSetLibrary.showsFigure]) nor [alsoUsed] (e.g. an editor's unsaved screen)
  /// shows. Errors are ignored: a plate left over stays in the library, deletable there.
  Future<void> deleteUnused(Iterable<String> candidates,
      {Set<String> alsoUsed = const {}}) async {
    for (final id in {...candidates}) {
      try {
        if (alsoUsed.contains(id)) continue;
        if (!await _plates.isChosenPlate(id)) continue;
        if (await _stageSets.showsFigure(id)) continue;
        await _plates.deletePlate(id);
      } catch (_) {
        // Left in the library.
      }
    }
  }
}
