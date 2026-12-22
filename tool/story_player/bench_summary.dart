// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

/// The frame budget at 60 Hz (ms): a frame whose build or raster takes longer misses it.
const double frameBudgetMs = 16.7;

/// The median, 90th percentile and worst of some frame times (ms).
typedef BenchStats = ({double p50, double p90, double max});

/// One measured case of a lab's benchmark (plan tablet-effects): the lab, the case, the
/// frames measured, build and raster times, and the frames over [frameBudgetMs].
typedef BenchCase = ({
  String lab,
  String name,
  int frames,
  BenchStats build,
  BenchStats raster,
  int over,
});

/// The median, 90th percentile and worst of [values] (the labs' own rule: the value at
/// `floor(q · n)` of the sorted list).
BenchStats benchStats(List<double> values) {
  if (values.isEmpty) return (p50: 0, p90: 0, max: 0);
  final sorted = [...values]..sort();
  double at(double q) =>
      sorted[math.min(sorted.length - 1, (q * sorted.length).floor())];
  return (p50: at(0.5), p90: at(0.9), max: sorted.last);
}

double _ms(Duration d) => d.inMicroseconds / 1000;

/// The case [name] of [lab] from build and raster times (ms, one pair per frame): a frame is
/// over the budget when its build or its raster takes longer than [frameBudgetMs] (the two
/// run in parallel, so either one alone makes the frame late).
BenchCase benchCaseOf(
    String lab, String name, List<({double build, double raster})> frames) {
  return (
    lab: lab,
    name: name,
    frames: frames.length,
    build: benchStats([for (final f in frames) f.build]),
    raster: benchStats([for (final f in frames) f.raster]),
    over: frames
        .where((f) => f.build > frameBudgetMs || f.raster > frameBudgetMs)
        .length,
  );
}

/// [benchCaseOf] from Flutter's [ui.FrameTiming]s.
BenchCase benchCaseOfTimings(
        String lab, String name, Iterable<ui.FrameTiming> timings) =>
    benchCaseOf(lab, name, [
      for (final t in timings)
        (build: _ms(t.buildDuration), raster: _ms(t.rasterDuration)),
    ]);

/// Where the numbers come from: the device, its OS, the build mode and the screen.
typedef BenchDevice = ({
  String device,
  String os,
  String mode,
  String screen,
});

String _f(double v) => v.toStringAsFixed(1);

String _triple(BenchStats s) => '${_f(s.p50)} / ${_f(s.p90)} / ${_f(s.max)}';

/// The summary of "Measure all" as copyable text: a header with the device, OS, build mode,
/// screen and time, one Markdown table row per case (build and raster p50 / p90 / max in ms,
/// frames, frames over the budget), the cases whose build or raster p90 is over the budget
/// (each a `TASKS.md` line when measured on a real device) and the labs [notMeasured] names.
String formatBenchSummary(BenchDevice device, List<BenchCase> cases,
    {required DateTime at, List<String> notMeasured = const []}) {
  String slow(BenchCase c) => [
        if (c.build.p90 > frameBudgetMs) 'build ${_f(c.build.p90)} ms',
        if (c.raster.p90 > frameBudgetMs) 'raster ${_f(c.raster.p90)} ms',
      ].join(', ');
  final over = [
    for (final c in cases)
      if (slow(c).isNotEmpty) '- ${c.lab}: ${c.name} (p90 ${slow(c)})',
  ];
  final stamp = at.toUtc().toIso8601String().split('.').first;
  return [
    'Measure all (tool/story_player, plan tablet-effects)',
    'Device: ${device.device}',
    'OS: ${device.os}',
    'Build mode: ${device.mode}',
    'Screen: ${device.screen}',
    'Measured: ${stamp}Z; build and raster p50 / p90 / max in ms; '
        'over: frames whose build or raster took longer than $frameBudgetMs ms',
    '',
    '| Lab | Case | Frames | Build | Raster | Over $frameBudgetMs ms |',
    '| --- | --- | --- | --- | --- | --- |',
    for (final c in cases)
      '| ${c.lab} | ${c.name.replaceAll('|', '/')} | ${c.frames} | '
          '${_triple(c.build)} | ${_triple(c.raster)} | ${c.over} |',
    '',
    if (over.isEmpty)
      'Build or raster p90 over $frameBudgetMs ms: none'
    else ...[
      'Build or raster p90 over $frameBudgetMs ms (${over.length}):',
      ...over,
    ],
    if (notMeasured.isNotEmpty) ...[
      '',
      'Not measured (${notMeasured.length}):',
      for (final n in notMeasured) '- $n',
    ],
  ].join('\n');
}

/// [summary] as the log's one `EFFECTS_BENCH` block: every line prefixed, between a `summary`
/// and a `summary end` line (each line printed on its own, so no log cuts it).
List<String> benchSummaryLog(String summary) => [
      'EFFECTS_BENCH summary',
      for (final line in summary.split('\n')) 'EFFECTS_BENCH | $line',
      'EFFECTS_BENCH summary end',
    ];
