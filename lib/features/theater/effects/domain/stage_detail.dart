// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

// The stage's detail levels (plan lit-figures-and-shadows; ADR-0037 "The stage adapts its detail
// to the measured device speed"): the stage measures its own raster times against the display's
// frame and plays at one of three levels. What each level changes is the one table below
// ([DetailBudget.of]); when a level changes is the meter's rule ([nextDetail], [startDetail],
// [goodShow]). The level is a device preference, never story data: a script is lit the same way
// and has the same weather at every level. Pure Dart.

/// How much the stage draws: everything ([full]), the cheaper fallbacks ([lean]), the least that
/// keeps the story's meaning ([minimal]).
enum StageDetail {
  full,
  lean,
  minimal;

  /// One level down (cheaper); [minimal] stays.
  StageDetail get down => switch (this) {
        full => lean,
        lean || minimal => minimal,
      };

  /// One level up (richer); [full] stays.
  StageDetail get up => switch (this) {
        minimal => lean,
        lean || full => full,
      };
}

/// How a figure standing in the key is lit (plan lit-figures-and-shadows): a lit edge with a
/// brighter and a darker half ([edgeAndHalves]), the lit edge alone ([edgeOnly]) or not at all
/// ([none]; the grade still lights it with the picture).
enum FigureLightDetail { edgeAndHalves, edgeOnly, none }

/// What one [StageDetail] level allows (ADR-0037's table).
final class DetailBudget {
  const DetailBudget._({
    required this.level,
    required this.shadowBakeScale,
    required this.silhouetteShadows,
    required this.figureLight,
    required this.particleFactor,
    required this.glints,
    required this.blurredGlow,
    required this.practicals,
  });

  /// The level this budget is for.
  final StageDetail level;

  /// The size a figure's shadow silhouette is baked at, as a share of its full bake (1, 0.5;
  /// 0 at [StageDetail.minimal]: every shadow an oval).
  final double shadowBakeScale;

  /// How many figures cast their silhouette (unlimited, 4, 0); the figures beyond it, the ones
  /// furthest from the light, cast an oval under the feet.
  final int silhouetteShadows;

  /// How the figures standing in the key are lit.
  final FigureLightDetail figureLight;

  /// The factor on particle counts (1, 0.6, 0.35; within ADR-0022's caps; read by plan
  /// weather-renderers).
  final double particleFactor;

  /// Whether glints and splashes play (plan weather-renderers).
  final bool glints;

  /// Whether the blurred glow passes play (plan weather-renderers).
  final bool blurredGlow;

  /// The most practical lights the grade draws (plan light-sources-and-shapes).
  final int practicals;

  /// No limit on silhouette shadows.
  static const int unlimited = 1 << 30;

  static const DetailBudget full = DetailBudget._(
    level: StageDetail.full,
    shadowBakeScale: 1,
    silhouetteShadows: unlimited,
    figureLight: FigureLightDetail.edgeAndHalves,
    particleFactor: 1,
    glints: true,
    blurredGlow: true,
    practicals: 6,
  );

  static const DetailBudget lean = DetailBudget._(
    level: StageDetail.lean,
    shadowBakeScale: 0.5,
    silhouetteShadows: 4,
    figureLight: FigureLightDetail.edgeOnly,
    particleFactor: 0.6,
    glints: false,
    blurredGlow: true,
    practicals: 4,
  );

  static const DetailBudget minimal = DetailBudget._(
    level: StageDetail.minimal,
    shadowBakeScale: 0,
    silhouetteShadows: 0,
    figureLight: FigureLightDetail.none,
    particleFactor: 0.35,
    glints: false,
    blurredGlow: false,
    practicals: 3,
  );

  /// The budget of [level].
  static DetailBudget of(StageDetail level) => switch (level) {
        StageDetail.full => full,
        StageDetail.lean => lean,
        StageDetail.minimal => minimal,
      };

  @override
  String toString() => 'DetailBudget(${level.name})';
}

/// The frames one measuring window holds.
const int detailWindowFrames = 120;

/// The share of a frame a window's raster p90 may take before the level steps down.
const double detailStepDownShare = 0.9;

/// The share of a frame every window's raster p90 stays under in a good show.
const double detailGoodShare = 0.6;

/// The good shows in a row after which the next show starts one level up.
const int detailGoodShowsToStepUp = 3;

/// The 90th percentile of [values] (nearest rank); 0 for none.
double p90(List<double> values) {
  if (values.isEmpty) return 0;
  final sorted = [...values]..sort();
  final rank = (0.9 * sorted.length).ceil() - 1;
  return sorted[math.max(0, math.min(sorted.length - 1, rank))];
}

/// The level after one measuring window of raster times [rasterMs] (ms) on a display whose frame
/// lasts [frameMs]: one level down when the window's p90 is above [detailStepDownShare] of a
/// frame, else [now]. Never up: within a show the level only falls (ADR-0037).
StageDetail nextDetail(StageDetail now, List<double> rasterMs, double frameMs) {
  if (rasterMs.isEmpty || frameMs <= 0) return now;
  return p90(rasterMs) > detailStepDownShare * frameMs ? now.down : now;
}

/// Whether a show whose measuring windows had the raster p90s [windowP90s] (ms) on a display
/// whose frame lasts [frameMs] was a good one: at least one window, every one under
/// [detailGoodShare] of a frame.
bool goodShow(List<double> windowP90s, double frameMs) =>
    windowP90s.isNotEmpty &&
    windowP90s.every((p) => p < detailGoodShare * frameMs);

/// The level a show starts at: [StageDetail.full] without a [kept] one (the first show on a
/// device, measured from its first window on); else the kept level, one up when the app
/// [version] differs from the one that measured it ([keptVersion]: the renderers changed) or
/// after [detailGoodShowsToStepUp] good shows in a row ([goodShows]).
StageDetail startDetail(
    {StageDetail? kept,
    String? keptVersion,
    required String version,
    required int goodShows}) {
  if (kept == null) return StageDetail.full;
  if (keptVersion != version || goodShows >= detailGoodShowsToStepUp) {
    return kept.up;
  }
  return kept;
}

/// The good shows in a row to keep after a show that started with [before] of them: none when
/// its level [stepped] down or a [finished] show wasn't [good]; one more after a finished good
/// show; as before for a show left early without a step (too little to judge).
int goodShowsAfter(int before,
    {required bool stepped, required bool finished, required bool good}) {
  if (stepped) return 0;
  if (!finished) return before;
  return good ? before + 1 : 0;
}
