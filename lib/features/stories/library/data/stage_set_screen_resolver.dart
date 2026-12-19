// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

import '../../stage_sets/stage_sets.dart';
import '../domain/screen_resolution.dart';

/// Resolves a story's screen references over the family's stage sets: the screen's flat image
/// as stored (painted now if its recipe changed), and the colours of its base: a plate's
/// drawing's measured colours, a paper fill's own colours.
final class StageSetScreenResolver implements ScreenResolver {
  StageSetScreenResolver(this._stageSets, this._flats, this._library);

  final StageSetLibrary _stageSets;
  final StageSetFlats _flats;
  final FigureCatalog _library;

  @override
  Future<ResolvedScreen?> resolve(ScreenRef ref) async {
    final named = screenOfRef(ref);
    if (named == null) return null;
    final set = await _stageSets.stageSet(named.set);
    final screen = set?.screens.where((s) => s.id == named.screen).firstOrNull;
    if (set == null || screen == null) return null;
    final flat = await _flats.flatOf(set.id, screen);
    if (flat == null) return null;
    return ResolvedScreen(DrawingRef(flat.value),
        palette: await _palette(screen.base));
  }

  Future<List<int>?> _palette(ScreenBase base) async => switch (base) {
        PaperScreenBase(fill: SolidFill(:final argb)) => [argb],
        PaperScreenBase(
          fill: GradientFill(:final topArgb, :final bottomArgb)
        ) =>
          [topArgb, bottomArgb],
        PlateScreenBase(:final plate) => switch (
              await _library.figure(FigureId(plate.id))) {
            final figure? => (await _library.drawingMetadata(figure.drawing))
                ?.measured
                ?.colours
                .map((c) => c.argb)
                .toList(),
            null => null,
          },
      };
}
