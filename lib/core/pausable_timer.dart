// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

/// A one-shot timer whose time passes only while it runs (plan player-pause): [pause] holds it,
/// [resume] goes on with the time it had left. It fires [onFire] once, after [duration] of
/// running time; [cancel] drops it. Every call is safe at any time (a paused timer paused again,
/// a fired one resumed or cancelled).
final class PausableTimer {
  /// Starts running at once unless [paused]. [now] reads the wall clock (tests pass the fake
  /// clock of their binding).
  PausableTimer(Duration duration, this._onFire,
      {bool paused = false, DateTime Function()? now})
      : _remaining = duration < Duration.zero ? Duration.zero : duration,
        _now = now ?? DateTime.now {
    if (!paused) _start();
  }

  final void Function() _onFire;
  final DateTime Function() _now;
  Duration _remaining;
  Timer? _timer;
  DateTime? _since;
  var _done = false;

  /// Whether it fired or was cancelled.
  bool get isDone => _done;

  /// Whether it is held now (not done and not running).
  bool get isPaused => !_done && _timer == null;

  /// The running time it has left.
  Duration get remaining {
    final since = _since;
    final left =
        since == null ? _remaining : _remaining - _now().difference(since);
    return _done || left < Duration.zero ? Duration.zero : left;
  }

  /// Holds the timer; its time stops.
  void pause() {
    final timer = _timer;
    if (_done || timer == null) return;
    timer.cancel();
    _timer = null;
    _remaining = remaining;
    _since = null;
  }

  /// Goes on with the time left.
  void resume() {
    if (_done || _timer != null) return;
    _start();
  }

  /// Drops the timer; it never fires.
  void cancel() {
    _done = true;
    _timer?.cancel();
    _timer = null;
  }

  void _start() {
    _since = _now();
    _timer = Timer(_remaining, () {
      if (_done) return;
      _done = true;
      _timer = null;
      _since = null;
      _onFire();
    });
  }
}
