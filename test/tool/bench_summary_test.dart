// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';

import '../../tool/story_player/bench_summary.dart';

/// The developer player's "Measure all" summary (tool/story_player, plan tablet-effects): the
/// statistics, the frames over the budget and the copyable text.
void main() {
  test('stats take the labs\' percentiles: floor(q · n) of the sorted values',
      () {
    expect(benchStats(const []), (p50: 0.0, p90: 0.0, max: 0.0));
    final ten = [for (var i = 10; i >= 1; i--) i.toDouble()];
    expect(benchStats(ten), (p50: 6.0, p90: 10.0, max: 10.0));
    expect(benchStats(const [3.0]), (p50: 3.0, p90: 3.0, max: 3.0));
  });

  test('a frame is over the budget when its build or its raster is', () {
    final c = benchCaseOf('effects', 'rain paper', const [
      (build: 1, raster: 2),
      (build: 17, raster: 2),
      (build: 1, raster: 16.8),
      (build: 20, raster: 30),
      (build: 16.7, raster: 16.7),
    ]);
    expect(c.lab, 'effects');
    expect(c.name, 'rain paper');
    expect(c.frames, 5);
    expect(c.over, 3);
    expect(c.build.max, 20);
    expect(c.raster.p50, 16.7);
  });

  const device = (
    device: 'iPad Air (2020)',
    os: 'ios Version 18.7',
    mode: 'profile',
    screen: '2360 × 1640 px, 2.0 px/pt, 60 Hz',
  );
  final at = DateTime.utc(2026, 12, 22, 14, 5, 9, 123);

  test(
      'the summary names the device, the mode, one row per case, the slow '
      'cases and the labs not measured', () {
    final summary = formatBenchSummary(
        device,
        [
          benchCaseOf('effects', 'idle', const [
            (build: 0.84, raster: 1.26),
            (build: 1.0, raster: 1.5),
          ]),
          benchCaseOf('looks', 'worst: a | b', const [
            (build: 2, raster: 18),
            (build: 3, raster: 25),
          ]),
          benchCaseOf('lights', 'busy', const [(build: 20, raster: 5)]),
        ],
        at: at,
        notMeasured: ['Looks lab: closed before it finished; the run stopped']);
    expect(
        summary,
        'Measure all (tool/story_player, plan tablet-effects)\n'
        'Device: iPad Air (2020)\n'
        'OS: ios Version 18.7\n'
        'Build mode: profile\n'
        'Screen: 2360 × 1640 px, 2.0 px/pt, 60 Hz\n'
        'Measured: 2026-12-22T14:05:09Z; build and raster p50 / p90 / max in ms; '
        'over: frames whose build or raster took longer than 16.7 ms\n'
        '\n'
        '| Lab | Case | Frames | Build | Raster | Over 16.7 ms |\n'
        '| --- | --- | --- | --- | --- | --- |\n'
        '| effects | idle | 2 | 1.0 / 1.0 / 1.0 | 1.5 / 1.5 / 1.5 | 0 |\n'
        '| looks | worst: a / b | 2 | 3.0 / 3.0 / 3.0 | 25.0 / 25.0 / 25.0 | 2 |\n'
        '| lights | busy | 1 | 20.0 / 20.0 / 20.0 | 5.0 / 5.0 / 5.0 | 1 |\n'
        '\n'
        'Build or raster p90 over 16.7 ms (2):\n'
        '- looks: worst: a | b (p90 raster 25.0 ms)\n'
        '- lights: busy (p90 build 20.0 ms)\n'
        '\n'
        'Not measured (1):\n'
        '- Looks lab: closed before it finished; the run stopped');
  });

  test('a summary without slow cases says so', () {
    final summary = formatBenchSummary(
        device,
        [
          benchCaseOf('lights', 'scene 1', const [(build: 1, raster: 16.7)]),
        ],
        at: at);
    expect(summary, endsWith('\nBuild or raster p90 over 16.7 ms: none'));
  });

  test('the log block prefixes every line between a start and an end line', () {
    expect(benchSummaryLog('a\n\nb'), [
      'EFFECTS_BENCH summary',
      'EFFECTS_BENCH | a',
      'EFFECTS_BENCH | ',
      'EFFECTS_BENCH | b',
      'EFFECTS_BENCH summary end',
    ]);
  });
}
