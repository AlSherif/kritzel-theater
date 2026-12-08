// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flame/components.dart';

/// Drives a visual over [seconds] of game time: calls [onProgress] every frame with the linear
/// progress 0..1 (exactly 1 on the last call) and completes [done] then. Removed from the tree,
/// it completes [done] at once (the stage went away mid-visual).
class StageTween extends Component {
  StageTween({required this.seconds, required this.onProgress})
      : assert(seconds > 0);

  final double seconds;
  final void Function(double t) onProgress;

  double _elapsed = 0;
  final Completer<void> _done = Completer<void>();

  /// Completes when the visual has ended (or the tween was removed).
  Future<void> get done => _done.future;

  @override
  void update(double dt) {
    if (_done.isCompleted) return;
    _elapsed += dt;
    // Tolerate the rounding of summed frame times, so the visual ends on its last frame.
    final t = _elapsed >= seconds - 1e-9 ? 1.0 : _elapsed / seconds;
    onProgress(t);
    if (t >= 1) {
      _done.complete();
      removeFromParent();
    }
  }

  @override
  void onRemove() {
    if (!_done.isCompleted) _done.complete();
    super.onRemove();
  }
}
