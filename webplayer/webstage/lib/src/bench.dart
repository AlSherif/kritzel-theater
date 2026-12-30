// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:math' as math;

/// The frame numbers of a measured run (plan web-stage-spike, Decision 10): from the intervals
/// between the stage's frames, in milliseconds.
typedef FrameStats = ({
  int frames,
  double meanMs,
  double p90Ms,
  double p99Ms,
  double over33Share,
});

/// The stats of [intervals] (milliseconds between frames).
FrameStats frameStats(List<double> intervals) {
  if (intervals.isEmpty) {
    return (frames: 0, meanMs: 0, p90Ms: 0, p99Ms: 0, over33Share: 0);
  }
  final sorted = [...intervals]..sort();
  double at(double share) =>
      sorted[math.min(sorted.length - 1, (share * sorted.length).floor())];
  return (
    frames: intervals.length,
    meanMs: intervals.reduce((a, b) => a + b) / intervals.length,
    p90Ms: at(0.9),
    p99Ms: at(0.99),
    over33Share: intervals.where((i) => i > 33).length / intervals.length,
  );
}

/// Records a measured run: the page's moments (milliseconds since it started loading) and the
/// intervals between the stage's frames while the show plays.
final class BenchRecorder {
  BenchRecorder(this.story);

  final String story;
  double? firstFrameMs, stageOpenMs, endMs;
  final intervals = <double>[];
  Duration? _last;
  bool _recording = false;

  void start(double now) {
    stageOpenMs = now;
    _recording = true;
    _last = null;
  }

  /// A frame at [timestamp] (the frame callback's).
  void frame(Duration timestamp) {
    if (!_recording) return;
    if (_last case final last?) {
      intervals.add((timestamp - last).inMicroseconds / 1000);
    }
    _last = timestamp;
  }

  void end(double now) {
    endMs = now;
    _recording = false;
  }

  bool get recording => _recording;

  /// The result as JSON for the measuring server.
  String result(
      {required String browser,
      required String renderer,
      required List<({String url, int transferred, int encoded})> resources}) {
    final stats = frameStats(intervals);
    return const JsonEncoder.withIndent(' ').convert({
      'story': story,
      'browser': browser,
      'renderer': renderer,
      'firstFrameMs': firstFrameMs,
      'stageOpenMs': stageOpenMs,
      'endMs': endMs,
      'showSeconds': endMs == null || stageOpenMs == null
          ? null
          : (endMs! - stageOpenMs!) / 1000,
      'frames': {
        'count': stats.frames,
        'meanMs': stats.meanMs,
        'p90Ms': stats.p90Ms,
        'p99Ms': stats.p99Ms,
        'over33Share': stats.over33Share,
      },
      'transferredBytes':
          resources.fold<int>(0, (sum, r) => sum + r.transferred),
      'resources': [
        for (final r in resources)
          {'url': r.url, 'transferred': r.transferred, 'encoded': r.encoded},
      ],
    });
  }
}
