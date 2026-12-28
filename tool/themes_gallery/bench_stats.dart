// SPDX-License-Identifier: AGPL-3.0-or-later

/// One frame's times in milliseconds.
typedef FrameTimes = ({double build, double raster});

/// The numbers of one bench case (plan media-painter, T5 and Decision 5): frames, the build
/// (UI thread: build, layout, paint) and raster times' p50, p90 and max, and the frames over
/// 16.7 ms and over 33.4 ms. Pure, so it is tested without a device.
Map<String, Object> benchStats(
    {required String look,
    required String visit,
    required double seconds,
    required List<FrameTimes> frames}) {
  final build = [for (final f in frames) f.build]..sort();
  final raster = [for (final f in frames) f.raster]..sort();
  double at(List<double> sorted, double q) =>
      sorted.isEmpty ? 0 : sorted[((sorted.length - 1) * q).round()];
  double r(double v) => (v * 10).round() / 10;
  return {
    'look': look,
    'visit': visit,
    'seconds': r(seconds),
    'frames': frames.length,
    'build_p50': r(at(build, 0.5)),
    'build_p90': r(at(build, 0.9)),
    'build_max': r(at(build, 1)),
    'raster_p50': r(at(raster, 0.5)),
    'raster_p90': r(at(raster, 0.9)),
    'raster_max': r(at(raster, 1)),
    'over_16_build': build.where((v) => v > 16.7).length,
    'over_16_raster': raster.where((v) => v > 16.7).length,
    'over_16': frames.where((f) => f.build > 16.7 || f.raster > 16.7).length,
    'over_33': frames.where((f) => f.build > 33.4 || f.raster > 33.4).length,
  };
}

/// Decision 5's limits for one case on a real phone or tablet in a profile build: build and
/// raster p90 at most 8 ms each and no more than 1 frame in 100 over 16.7 ms. On an emulator
/// only the UI thread is judged ([rasterJudged] false): p90 at most [buildLimit] (8 ms in a
/// profile build, 16 ms where only debug builds run).
List<String> benchMisses(Map<String, Object> row,
    {double buildLimit = 8, bool rasterJudged = true}) {
  final misses = <String>[];
  final build = row['build_p90']! as double,
      raster = row['raster_p90']! as double;
  final frames = row['frames']! as int;
  if (build > buildLimit) {
    misses.add('build p90 $build ms over $buildLimit ms');
  }
  if (rasterJudged) {
    if (raster > 8) misses.add('raster p90 $raster ms over 8 ms');
    final over = row['over_16']! as int;
    if (over * 100 > frames) {
      misses.add('$over of $frames frames over 16.7 ms');
    }
  }
  return misses;
}
