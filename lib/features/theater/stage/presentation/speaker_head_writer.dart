// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Writes the speaking figure's head point into [head], but never during the build phase
/// (review "Lights & stage" H1: moved out of `TheaterGame`).
///
/// Flame's `GameWidget` runs `update(0)` inside its `LayoutBuilder` whenever it is rebuilt or
/// resized (a screen's `setState`, the system bars going away). Notifying the caption overlay
/// then would rebuild a widget outside that builder during build ("setState() or
/// markNeedsBuild() called during build", the speaker-cue flake). Such a write happens right
/// after the frame instead; the latest value wins. After [close] nothing is written any more
/// (a removed stage's notifier may be disposed already).
final class SpeakerHeadWriter {
  /// [attached]: whether the game has a widget (a game driven by tests has none, and so no
  /// build phase).
  SpeakerHeadWriter(this.head, {required bool Function() attached})
      : _attached = attached;

  final ValueNotifier<Offset?> head;
  final bool Function() _attached;

  /// Whether a write waits for the end of the frame.
  bool _deferred = false;
  Offset? _pending;
  bool _closed = false;

  /// Writes [value] at once outside the build phase, else right after the frame.
  void write(Offset? value) {
    if (_closed) return;
    if (!_attached() ||
        SchedulerBinding.instance.schedulerPhase !=
            SchedulerPhase.persistentCallbacks) {
      _deferred = false;
      head.value = value;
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
      head.value = _pending;
    });
  }

  /// The stage is gone: no write from now on, a deferred one is dropped.
  void close() => _closed = true;
}
