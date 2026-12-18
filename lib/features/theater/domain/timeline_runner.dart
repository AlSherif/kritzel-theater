// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/story_script/story_script.dart';

import 'stage_port.dart';
import 'voice_source.dart';

/// Plays a [ValidScript] through a [StagePort] and a [VoiceSource].
///
/// Scenes play in order: the transition (`beginScene`), then the travel if any (its scroll and its
/// `during` steps start together; the travel ends when both have ended), then the timeline. Steps
/// play one after another; a [TogetherStep] starts all its children and ends when the last one has
/// ended. A line shows its caption, is spoken, and only then is the caption cleared and the next
/// step started. If the voice fails, the line's estimated length is waited on the stage clock
/// instead, and every further line of the run does the same (captions without a voice).
///
/// A runner plays once. Errors of the stage propagate out of [play].
class TimelineRunner {
  TimelineRunner({
    required StagePort stage,
    required VoiceSource voice,
    required String language,
  })  : _stage = stage,
        _voice = voice,
        _language = language;

  final StagePort _stage;
  final VoiceSource _voice;

  /// Language of the lines (BCP 47), passed to the voice source.
  final String _language;

  final _cancelSignal = Completer<void>();
  var _started = false;
  var _cancelled = false;
  var _voiceFailed = false;
  var _cast = <RoleId, CastMember>{};

  /// Plays [validScript]. Completes after the last step, or early (without error) after [cancel].
  ///
  /// Throws a [StateError] when called a second time.
  Future<void> play(ValidScript validScript) async {
    if (_started) throw StateError('A TimelineRunner plays only once.');
    _started = true;
    final script = validScript.script;
    _cast = {for (final member in script.cast) member.id: member};
    try {
      for (final (index, scene) in script.scenes.indexed) {
        _checkCancelled();
        await _guard(_stage.beginScene(index, scene));
        final travel = scene.travel;
        if (travel != null) {
          _checkCancelled();
          await Future.wait([
            _guard(_stage.scroll(travel)),
            _steps(travel.during),
          ]);
        }
        await _steps(scene.timeline);
      }
    } on Object {
      // After cancel, play ends quietly, whatever the pending port calls did.
      if (!_cancelled) rethrow;
    }
  }

  /// Stops the show: stops the voice; after this the runner makes no further port calls and
  /// [play] completes without error.
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _cancelSignal.complete();
    _voice.stop().ignore();
  }

  Future<void> _steps(List<TimelineStep> steps) async {
    for (final step in steps) {
      await _step(step);
    }
  }

  Future<void> _step(TimelineStep step) async {
    _checkCancelled();
    switch (step) {
      case SayStep(:final speaker, :final text):
        await _say(speaker, text);
      case WaitStep(:final duration):
        await _guard(_stage.wait(duration));
      case TogetherStep(:final steps):
        await Future.wait([for (final child in steps) _step(child)]);
      case EnterStep() || ExitStep() || MoveStep() || GestureStep():
        await _guard(_stage.animate(step));
    }
  }

  Future<void> _say(Speaker speaker, String text) async {
    final (name, role, voice) = switch (speaker) {
      Narrator() => (null, null, Voice.standard),
      RoleSpeaker(:final role) => (
          _cast[role]?.name ?? role.value,
          role,
          _cast[role]?.voice ?? Voice.standard,
        ),
    };
    _stage.showCaption(Caption(speakerName: name, text: text, role: role));
    if (!_voiceFailed) {
      try {
        await _guard(_voice.speak(
          text,
          language: _language,
          pitch: voice.pitch,
          speed: voice.speed,
          narrator: speaker is Narrator,
        ));
      } on _Cancelled {
        rethrow;
      } on Object {
        // Any failure of the voice (not only VoiceUnavailable) must not stop the show.
        _voiceFailed = true;
      }
    }
    if (_voiceFailed) {
      _checkCancelled();
      await _guard(_stage.wait(lineLength(text, voice.speed)));
    }
    _checkCancelled();
    _stage.clearCaption();
  }

  /// Waits for [work], or less if the show is cancelled meanwhile; throws [_Cancelled] when it was.
  Future<void> _guard(Future<void> work) async {
    await Future.any([work, _cancelSignal.future]);
    _checkCancelled();
  }

  void _checkCancelled() {
    if (_cancelled) throw const _Cancelled();
  }
}

/// Estimated speaking time of [text] at the voice [speed]: its word count at
/// [ScriptLimits.wordsPerMinute] × [speed]. The same formula as `estimateLength` in
/// `story_script` (repeated here so that module's public interface stays unchanged).
Duration lineLength(String text, double speed) {
  final trimmed = text.trim();
  final words = trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
  final rate = speed > 0 && speed.isFinite ? speed : 1.0;
  final microseconds = words *
      Duration.microsecondsPerMinute /
      (ScriptLimits.wordsPerMinute * rate);
  return Duration(microseconds: microseconds.round());
}

/// Unwinds [TimelineRunner.play] after a cancel.
final class _Cancelled implements Exception {
  const _Cancelled();
}
