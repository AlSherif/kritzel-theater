// SPDX-License-Identifier: AGPL-3.0-or-later

/// The fallback for slow devices (plan media-painter, Decision 6; the look check's "simply
/// there"): drawing in is watched over the first two screens that draw in; when more than a
/// third of their frames took over 33 ms, everything is shown finished for the rest of the app's
/// run. A slow device must never stutter through every screen.
///
/// A "screen" here is a spell of drawing in: from the first element that starts drawing while
/// none is, until the last one has finished. Pure: the caller feeds it the frames.
final class SlowDeviceRule {
  SlowDeviceRule({
    this.screens = 2,
    this.slowFrameMilliseconds = 33,
    this.share = 1 / 3,
    this.minFrames = 12,
  });

  /// How many screens are watched before the rule decides.
  final int screens;

  /// A frame longer than this counts as slow.
  final double slowFrameMilliseconds;

  /// More than this share of slow frames switches drawing in off.
  final double share;

  /// A decision needs at least this many frames; with fewer the watch goes on for a screen more.
  final int minFrames;

  int _spells = 0, _frames = 0, _slow = 0;
  bool _drawing = false;
  bool? _decision;

  /// Whether the rule has decided (then no more frames are counted).
  bool get decided => _decision != null;

  /// True once the device was found too slow: show everything finished.
  bool get finishedOnly => _decision ?? false;

  int get framesSeen => _frames;
  int get slowFramesSeen => _slow;

  /// Drawing in started on a screen where nothing was drawing.
  void spellStarted() {
    if (decided) return;
    _drawing = true;
  }

  /// One frame passed while something was drawing in; it took [milliseconds].
  void frame(double milliseconds) {
    if (decided || !_drawing) return;
    _frames++;
    if (milliseconds > slowFrameMilliseconds) _slow++;
  }

  /// Everything on the screen has finished drawing in.
  void spellEnded() {
    if (decided || !_drawing) return;
    _drawing = false;
    _spells++;
    if (_spells >= screens && _frames >= minFrames) {
      _decision = _slow > _frames * share;
    }
  }
}
