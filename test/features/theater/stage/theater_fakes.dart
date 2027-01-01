// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption.dart';
import 'package:kritzel_theater/features/theater/stage/domain/stage_port.dart';

import '../../audio/voices/voice_fakes.dart';

export '../../audio/voices/voice_fakes.dart';

/// A stage that records its calls. By default every visual ends at once (in a microtask); with
/// [manual], each returns a pending future the test completes through [pending].
class FakeStage implements StagePort {
  FakeStage(this.log, {this.manual = false, this.failOn});

  final CallLog log;
  final bool manual;

  /// Makes the call whose log entry equals this string fail with a [StateError].
  final String? failOn;

  /// Pending calls (manual mode), by log entry, in call order.
  final Map<String, Completer<void>> pending = {};

  /// Every caption shown, in order.
  final List<Caption> captions = [];

  /// The show's opening and closing as played (`open <kind>`, `close <kind>`), each with the
  /// number of calls logged before it. Kept apart from the call log, so the scene tests read
  /// as before; they end at once, in manual mode too.
  final List<(String, int)> frame = [];

  Future<void> _visual(String entry) {
    log.add(entry);
    if (entry == failOn) {
      return Future.error(StateError('stage failed: $entry'));
    }
    if (!manual) return Future(() => log.add('done $entry'));
    final completer = Completer<void>();
    pending[entry] = completer;
    return completer.future.then((_) => log.add('done $entry'));
  }

  /// Completes the pending call [entry] (manual mode).
  void finish(String entry) => pending.remove(entry)!.complete();

  @override
  Future<void> beginScene(int index, Scene scene) =>
      _visual('begin $index ${scene.id}');

  @override
  Future<void> open(Change opening) {
    frame.add(('open ${opening.kind.name}', log.calls.length));
    return Future.value();
  }

  @override
  Future<void> close(Change closing) {
    frame.add(('close ${closing.kind.name}', log.calls.length));
    return Future.value();
  }

  @override
  Future<void> scroll(Travel travel) => _visual('scroll');

  @override
  Future<void> animate(TimelineStep step) => _visual(switch (step) {
        EnterStep(:final role) => 'animate EnterStep ${role.value}',
        ExitStep(:final role) => 'animate ExitStep ${role.value}',
        MoveStep(:final role) => 'animate MoveStep ${role.value}',
        GestureStep(:final role) => 'animate ${step.runtimeType} ${role.value}',
        _ => 'animate unexpected ${step.runtimeType}',
      });

  @override
  Future<void> effect(TimelineStep step) => _visual(switch (step) {
        StageEffectStep(:final effect) => 'effect ${effect.id}',
        StageEffectEnd(:final effect) => 'effect end ${effect?.id ?? 'all'}',
        _ => 'effect ${step.runtimeType}',
      });

  @override
  Future<void> wait(Duration duration) =>
      _visual('wait ${duration.inMilliseconds}ms');

  @override
  void showCaption(Caption caption) {
    captions.add(caption);
    log.add('caption ${caption.speakerName ?? 'narrator'}: ${caption.text}');
  }

  @override
  void clearCaption() => log.add('clear');

  /// Whether the stage is held now ([pause]); the calls are logged.
  var paused = false;

  @override
  void pause() {
    paused = true;
    log.add('pause stage');
  }

  @override
  void resume() {
    paused = false;
    log.add('resume stage');
  }
}
