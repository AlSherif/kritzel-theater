// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/scheduler.dart';

import '../../effects/effects.dart'
    show StageDetail, detailWindowFrames, goodShow, nextDetail, p90;

/// The app version as the stage's detail meter knows it (ADR-0037: "a new app version starts
/// one level up once"): the version in `pubspec.yaml` (a test keeps them equal; the app has no
/// package to read it at run time).
const String stageAppVersion = '0.1.0+1';

/// The stage's own speed meter (plan lit-figures-and-shadows; ADR-0037): while a show plays it
/// reads the engine's frame timings ([SchedulerBinding.addTimingsCallback], the raster times)
/// in windows of [detailWindowFrames] frames against the display's frame ([frameMs]). A window
/// whose raster p90 is above 0.9 of a frame asks for one level down ([nextDetail]); the level
/// changes at most once per window and only at a scene change or at the end of a window while
/// nothing one-shot runs ([calm]), so nothing pops mid-effect; it never goes up within a show.
/// [onLevel] gets each new level. `flutter test` seldom reports
/// frame timings (only a test that lasts seconds): the level mostly stays where it starts.
class StagePace {
  StagePace({
    required StageDetail level,
    required this.frameMs,
    required this.sceneIndex,
    required this.calm,
    required this.onLevel,
  }) : _level = level;

  /// How long a frame lasts on this display (ms).
  /// Updated when the display's refresh rate changes during a show.
  double frameMs;

  /// The scene playing now (null before the first).
  final int? Function() sceneIndex;

  /// Whether nothing one-shot runs now (no scene change, no burst).
  final bool Function() calm;

  /// Called with each new level.
  final void Function(StageDetail level) onLevel;

  StageDetail _level;
  StageDetail? _pending;
  int? _scene;
  bool _listening = false;
  bool _stepped = false;
  final List<double> _window = [];
  final List<double> _windowP90s = [];

  /// The level the stage plays at now.
  StageDetail get level => _level;

  /// Whether it listens to the frame timings now (a show plays).
  bool get listening => _listening;

  /// Whether the level stepped down during this show.
  bool get stepped => _stepped;

  /// The raster p90 of each window measured in this show (ms).
  List<double> get windowP90s => List.unmodifiable(_windowP90s);

  /// Whether this show has been a good one so far ([goodShow]).
  bool get good => goodShow(_windowP90s, frameMs);

  /// A show starts: the meter listens to the engine's frame timings.
  void begin() {
    _window.clear();
    _windowP90s.clear();
    _stepped = false;
    _pending = null;
    _scene = sceneIndex();
    if (_listening) return;
    _listening = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  /// The show ended (or the stage closed): the meter stops listening.
  void end() {
    if (!_listening) return;
    _listening = false;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  void _onTimings(List<FrameTiming> timings) => addRaster([
        for (final timing in timings)
          timing.rasterDuration.inMicroseconds / 1000,
      ]);

  /// Adds the raster times of frames drawn (ms; the engine's timings, or a test's).
  void addRaster(Iterable<double> rasterMs) {
    final scene = sceneIndex();
    if (scene != _scene) {
      _scene = scene;
      _apply();
    }
    for (final ms in rasterMs) {
      _window.add(ms);
      if (_window.length < detailWindowFrames) continue;
      _windowP90s.add(p90(_window));
      final next = nextDetail(_level, _window, frameMs);
      _window.clear();
      // At most one change per window: a pending one waits for its moment.
      if (next != _level && _pending == null) _pending = next;
      if (calm()) _apply();
    }
  }

  void _apply() {
    final next = _pending;
    if (next == null) return;
    _pending = null;
    if (next == _level) return;
    _level = next;
    _stepped = true;
    onLevel(next);
  }
}
