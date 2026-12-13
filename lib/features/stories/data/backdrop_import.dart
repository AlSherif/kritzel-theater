// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

import '../domain/stage_set.dart';
import '../domain/stage_set_library.dart';
import 'library_flat_painter.dart';

/// Makes or refreshes a scanned drawing's automatic background plate; null if it can't.
typedef PlateRefresher = Future<FigureId?> Function(DrawingId drawing);

/// Imports the M2.5 saved backdrops as stage sets (ADR-0015), one at a time, under the same
/// ids: a paper base stays paper, a drawing base becomes the drawing's automatic plate (paper
/// if it can't be made) with its kept figures behind the items. A placed figure starts
/// with its library figure's default role (one to one) and "makes sounds".
///
/// Idempotent and safe to stop between any two steps: a backdrop whose stage set already exists
/// is only finished, and a backdrop is finished only after its stage set is stored. A backdrop
/// that fails is left for the next start.
final class BackdropImport {
  BackdropImport(this._stageSets, this._handover, this._refreshPlate);

  final StageSetLibrary _stageSets;
  final BackdropHandover _handover;
  final PlateRefresher _refreshPlate;
  bool _stopped = false;
  Future<int>? _running;

  /// Runs one pass (a second call while it runs returns the same pass); completes with the
  /// number of backdrops handed over.
  Future<int> run() => _running ??= _run().whenComplete(() => _running = null);

  /// Stops after the backdrop in progress.
  void stop() => _stopped = true;

  Future<int> _run() async {
    var done = 0;
    for (final legacy in await _handover.pending()) {
      if (_stopped) break;
      try {
        final id = StageSetId(legacy.id.value);
        if (await _stageSets.stageSet(id) == null) {
          await _stageSets.save(await _stageSet(id, legacy));
        }
        if (_stopped) break;
        await _handover.finish(legacy.id);
        done++;
      } catch (_) {
        // Left for the next start (an unreadable plate image, a closed database).
      }
    }
    return done;
  }

  Future<StageSet> _stageSet(StageSetId id, LegacyBackdrop legacy) async {
    final ScreenBase base;
    final List<LegacyFigure> kept;
    switch (legacy.base) {
      case LegacyPaper(:final fill):
        base = PaperScreenBase(scriptFill(fill));
        kept = const [];
      case LegacyDrawing(:final drawing, kept: final figures):
        base = switch (await _plate(drawing)) {
          final plate? => PlateScreenBase(FigureRef(plate.value)),
          null => const PaperScreenBase(),
        };
        kept = figures;
    }
    // At most a screen's worth: the items first, then as many kept figures as fit.
    final room = StageSetLimits.maxFigures - legacy.items.length;
    final figures = [
      ...kept.take(room < 0 ? 0 : room),
      ...legacy.items.take(StageSetLimits.maxFigures),
    ];
    return StageSet(
      id: id,
      title: legacy.name,
      tags: legacy.tags,
      createdAt: legacy.createdAt,
      updatedAt: legacy.updatedAt,
      screens: [
        StageScreen(base: base, figures: [for (final f in figures) _placed(f)]),
      ],
    );
  }

  /// The drawing's automatic plate; null (paper) if it can't be made, also on an error (an
  /// unreadable drawing would otherwise keep the backdrop from ever being imported).
  Future<FigureId?> _plate(DrawingId drawing) async {
    try {
      return await _refreshPlate(drawing);
    } catch (_) {
      return null;
    }
  }

  PlacedFigure _placed(LegacyFigure f) {
    // One to one: the figure's default role is what it starts with (ADR-0015 as amended).
    final role = switch (f.role) {
      DefaultRole.actor => StageRole.actor,
      DefaultRole.movable => StageRole.movable,
      DefaultRole.fixed => StageRole.fixed,
    };
    return PlacedFigure.placed(
      id: switch (f.id) {
        final id? => PlacedFigureId(id.value),
        null => null,
      },
      figure: FigureRef(f.figure.value),
      x: f.x,
      y: f.y,
      scale: f.scale,
      facing: f.facing == StageFacing.left ? Facing.left : Facing.right,
      role: role,
      makesSounds: f.makesSounds,
      name: f.name,
    );
  }
}
