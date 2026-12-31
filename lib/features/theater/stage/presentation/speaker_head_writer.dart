// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Writes a value of the stage a widget listens to into [target], but never during the build
/// phase (review "Lights & stage" H1: moved out of `TheaterGame`).
///
/// Flame's `GameWidget` runs `update(0)` inside its `LayoutBuilder` whenever it is rebuilt or
/// resized (a screen's `setState`, the system bars going away). Notifying the caption overlay
/// then would rebuild a widget outside that builder during build ("setState() or
/// markNeedsBuild() called during build", the speaker-cue flake). Such a write happens right
/// after the frame instead; the latest value wins. After [close] nothing is written any more
/// (a removed stage's notifier may be disposed already).
final class AfterBuildWriter<T> {
  /// [attached]: whether the game has a widget (a game driven by tests has none, and so no
  /// build phase).
  AfterBuildWriter(this.target, {required bool Function() attached})
      : _attached = attached;

  final ValueNotifier<T> target;
  final bool Function() _attached;

  /// Whether a write waits for the end of the frame.
  bool _deferred = false;
  late T _pending;
  bool _closed = false;

  /// Writes [value] at once outside the build phase, else right after the frame.
  void write(T value) {
    if (_closed) return;
    if (!_attached() ||
        SchedulerBinding.instance.schedulerPhase !=
            SchedulerPhase.persistentCallbacks) {
      _deferred = false;
      target.value = value;
      return;
    }
    _pending = value;
    if (_deferred) return;
    _deferred = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      // A tick may have written a newer value meanwhile (it cleared the flag), and a removed
      // stage's notifier may be disposed already.
      if (!_deferred || _closed) return;
      _deferred = false;
      target.value = _pending;
    });
  }

  /// The stage is gone: no write from now on, a deferred one is dropped.
  void close() => _closed = true;
}

/// The writer of the speaking figure's head point.
typedef SpeakerHeadWriter = AfterBuildWriter<Offset?>;
