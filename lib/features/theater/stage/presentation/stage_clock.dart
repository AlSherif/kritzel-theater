// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';

/// The stage clock as device tests drive it (fix lights-stage-device-tests): every frame plays
/// the time it took, at most [maxFrameStep], and [played] adds it up.
///
/// CI's software-rendered emulators stall for 0.3 to 13 seconds a frame. A frame that long
/// steps over the moments a test reads (a spark's half second, a shadow on the far side of a
/// change of time, a frame of rain that has not yet landed): the stage jumps from before them
/// to after them. With [maxFrameStep] set, a slow device plays the show in slow motion
/// instead, every moment longer than the cap in at least one frame, and a test waits by
/// [played] (the show's own time), not by the clock on the wall. Unset (the app, and every test
/// that leaves it), a frame plays the time it took. Everything on the stage runs on this clock
/// (waits, visuals, effects, lights); only spoken lines keep the voices' own time.
mixin StageClock on FlameGame {
  /// The most stage time one frame plays (seconds); null: the time the frame took.
  @visibleForTesting
  double? maxFrameStep;

  /// The stage time played since the stage began (seconds, [maxFrameStep] applied).
  @visibleForTesting
  double get played => _played;
  double _played = 0;

  @override
  void update(double dt) {
    final step = math.min(dt, maxFrameStep ?? dt);
    _played += step;
    super.update(step);
  }

  /// Whether the family holds the show ([pause], plan player-pause); the engine stays paused
  /// meanwhile, whatever a test's [resumeEngine] asks.
  bool get showPaused => _showPaused;
  var _showPaused = false;

  /// Holds the stage (the stage port's pause): the engine stops, so this clock, every visual
  /// and every wait stop.
  void pause() {
    if (_showPaused) return;
    _showPaused = true;
    pauseEngine();
  }

  /// Goes on after [pause]; a test's own pause (`pauseWhen`) is not undone by it.
  void resume() {
    if (!_showPaused) return;
    _showPaused = false;
    super.resumeEngine();
  }

  /// Keeps the engine paused while the show is held ([pause]): a test's resume (through the
  /// probe) then only ends its own pause.
  @override
  void resumeEngine() {
    if (_showPaused) return;
    super.resumeEngine();
  }
}
