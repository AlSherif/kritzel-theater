// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../definitions/definitions_model.dart';

/// A medium's numbers as the renderers read them (plan media-painter, Decision 1): the look
/// check's statistics from `media.json`'s `settings`, each with the default the look check's
/// painter had, so a definition names only what differs. The `icon…` numbers say how the medium
/// draws an icon or another shape made of path parts (the look check's icon sets).
final class MediumNumbers {
  MediumNumbers(MediumDefinition medium)
      : renderer = medium.renderer,
        grain = medium.grain ?? 'fine',
        _s = medium.settings;

  final MediumRenderer renderer;
  final String grain;
  final Map<String, double> _s;

  double _n(String key, double fallback) => _s[key] ?? fallback;

  /// Line width, bristle count, opacity, bristle width range, grain strength, wobble, pressure.
  double get w => _n('w', 2.6);
  int get n => _n('n', 5).round();
  double get a => _n('a', 1);
  double get bw0 => _n('bw0', 1);
  double get bw1 => _n('bw1', 1);
  double get g => _n('g', 0);
  double get wob => _n('wob', 1);
  double get press => _n('press', 0.5);

  /// Lightness and colour jitter.
  double get dl => _n('dl', 0.05);
  double get dc => _n('dc', 0);

  /// Fill stroke width, opacity and spacing, fill passes, the tonal bed and a patch's reach.
  double get fw => _n('fw', 3);
  double get fa => _n('fa', 0.3);
  double get fsp => _n('fsp', 2.3);
  int get layers => _n('layers', 2).round();
  double get bed => _n('bed', 0.5);
  double get reach => _n('reach', 70);

  /// The finger paint's ridges, stroke lengths, turns, light, rim and coverage.
  double get ridge => _n('ridge', 0.5);
  double get fl0 => _n('fl0', 80);
  double get fl1 => _n('fl1', 230);
  double get turn => _n('turn', 1);
  double get light => _n('light', 0);
  double get rim => _n('rim', 0.3);
  double get cov => _n('cov', 0.42);

  /// The neon glow's wider strokes (plan Decision 2: three, no blur filter).
  int get glowStrokes => _n('glowStrokes', 3).round().clamp(0, 3);

  /// Whether the medium paints fills at all: finger paint and coloured pencil do (`filled`), the
  /// graphite only when it shades (`shading`), neon never.
  bool get fills => switch (renderer) {
        MediumRenderer.neon => false,
        MediumRenderer.graphite => _n('shading', 0) > 0,
        _ => _n('filled', 1) > 0,
      };

  /// An icon's line width as a share of [w], per 48 points of icon.
  double get iconLine => _n('iconLine', 1);

  /// The fill stroke's width inside an icon per 48 points (0: the medium's own width).
  double get iconFill => _n('iconFill', 0);

  /// Filled parts get no outline (finger paint: shapes only).
  bool get iconLinesOff => _n('iconLinesOff', 0) > 0;

  /// The icon's wobble, its outline gone over twice, its fill's bed, spacing and reach (0: the
  /// medium's own), and the offset of the neon echo (0: none).
  double get iconWob => _n('iconWob', 1);
  bool get iconTwice => _n('iconTwice', 0) > 0;
  double get iconBed => _n('iconBed', 0);
  double get iconFsp => _n('iconFsp', 0);
  double get iconReach => _n('iconReach', 0);
  double get iconEcho => _n('iconEcho', 0);

  /// The outline is the fill's own colour pressed harder, darkened by [outlineDarken] (design
  /// system section 4: coloured pencil); from [noOutlineFrom] points on a filled part has none.
  bool get outlineSelf => _n('outlineSelf', 0) > 0;
  double get outlineDarken => _n('outlineDarken', 0.3);
  double get noOutlineFrom => _n('noOutlineFrom', 0);
}
