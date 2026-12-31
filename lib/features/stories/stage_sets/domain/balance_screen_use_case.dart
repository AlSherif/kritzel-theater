// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings_model.dart'
    show Figure, FigureCatalog, FigureId, containedInFlat;

import 'balance_figures.dart';
import 'stage_set.dart';
import 'start_size.dart';

/// "Balance sizes" for one screen (plan figure-balancing; review "Lights & stage" H7): its
/// placed figures balanced ([balancePlacedFigures]) inside its plate's rectangle (`drawings`'
/// contain rule; the whole stage for paper or a gone plate), each figure's aspect from its
/// library figure's box (a gone one stays as it stands), the `huge` size class read through the
/// catalog ([hugeFigures]) so such a figure may stand taller.
final class BalanceScreen {
  const BalanceScreen(this._figures);

  final FigureCatalog _figures;

  /// [screen]'s placed figures balanced; [figures] are the library figures by id (boxes, the
  /// plate).
  Future<List<PlacedFigure>> call(
      StageScreen screen, Map<FigureId, Figure> figures) async {
    final plate = switch (screen.base) {
      PlateScreenBase(:final plate) => figures[FigureId(plate.id)],
      PaperScreenBase() => null,
    };
    final huge = await hugeFigures(_figures, [
      for (final f in screen.figures)
        if (f.role == StageRole.actor) f
    ]);
    return balancePlacedFigures(
      screen.figures,
      plate == null
          ? (left: 0.0, top: 0.0, right: 1.0, bottom: 1.0)
          : containedInFlat(plate.box.width, plate.box.height),
      aspectOf: (p) => switch (figures[FigureId(p.figure.id)]) {
        final Figure f when f.box.width > 0 && f.box.height > 0 =>
          f.box.width / f.box.height,
        _ => null,
      },
      hugeOf: (p) => huge.contains(FigureId(p.figure.id)),
    );
  }
}
