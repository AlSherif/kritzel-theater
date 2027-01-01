// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/audio/audio_model.dart'
    show
        AudioPlayback,
        Clip,
        NarratorSpeaker,
        RoleLineSpeaker,
        SpokenLine,
        VoiceShape,
        VoiceSource;
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show
        CastMember,
        ClipRef,
        EnterStep,
        ExitStep,
        FocusStep,
        GestureStep,
        GlowStep,
        LightStep,
        LightingEnd,
        LookStep,
        MoveStep,
        Narrator,
        OpaqueStep,
        ParticlesStep,
        RoleId,
        RoleSpeaker,
        SayStep,
        ScriptLimits,
        Speaker,
        StageEffectEnd,
        StageEffectStep,
        StoryScript,
        TimelineStep,
        TogetherStep,
        ValidScript,
        Voice,
        WaitStep,
        WashStep;

import '../../captions/captions_model.dart' show Caption;
import 'role_voices.dart';
import 'stage_port.dart';
import 'theater_clips.dart';

/// Plays a [ValidScript] through a [StagePort] and a [VoiceSource].
///
/// The show opens with the script's opening (`open`, after the first scene is shown under its
/// cover) and ends with its closing (`close`, format v5). Scenes play in order: the transition
/// (`beginScene`), then the travel if any (its scroll and its
/// `during` steps start together; the travel ends when both have ended), then the timeline. Steps
/// play one after another; a [TogetherStep] starts all its children and ends when the last one has
/// ended. A line shows its caption, is spoken, and only then is the caption cleared and the next
/// step started. If the voice fails, the line's estimated length is waited on the stage clock
/// instead, and every further line of the run does the same (captions without a voice).
///
/// A line with a recording plays its clip ([TheaterClips], [AudioPlayback]) when one resolves,
/// at most its played length (a recording's trim) plus [clipMargin] on the stage clock; a line whose clip doesn't resolve
/// or can't play is spoken by the voice. Stage effects go to [StagePort.effect]; figure effects
/// and transformations, like the other gestures, to [StagePort.animate].
///
/// Each role speaks with its effective voice ([roleVoices], applied once per show), so every
/// synthesized voice gets the same pitch and speed for a role. At the start the voice gets all
/// the show's lines in order ([VoiceSource.prepare]), so it can render them ahead.
///
/// [pause] holds the show (plan player-pause): the stage, the voice and the clip player hold
/// where they are, and no further step starts until [resume]; the show then goes on from
/// where it was. A pause before [play] holds the show before its first scene.
///
/// A runner plays once. Errors of the stage propagate out of [play].
class TimelineRunner {
  TimelineRunner({
    required StagePort stage,
    required VoiceSource voice,
    required String language,
    TheaterClips? clips,
    AudioPlayback? playback,
  })  : _stage = stage,
        _voice = voice,
        _language = language,
        _clips = clips,
        _playback = playback;

  /// How long past its duration a clip may play before the show goes on.
  static const clipMargin = Duration(seconds: 1);

  final StagePort _stage;
  final VoiceSource _voice;
  final TheaterClips? _clips;
  final AudioPlayback? _playback;

  /// Language of the lines (BCP 47), passed to the voice source.
  final String _language;

  final _cancelSignal = Completer<void>();
  var _started = false;
  var _cancelled = false;
  var _ended = false;

  /// Open while the show plays; while it is held ([pause]) the next port call waits for it.
  Completer<void>? _goOn;
  var _voiceFailed = false;
  var _cast = <RoleId, CastMember>{};
  var _voices = <RoleId, Voice>{};

  /// Plays [validScript]. Completes after the last step, or early (without error) after [cancel].
  ///
  /// Throws a [StateError] when called a second time.
  Future<void> play(ValidScript validScript) async {
    if (_started) throw StateError('A TimelineRunner plays only once.');
    _started = true;
    final script = validScript.script;
    _cast = {for (final member in script.cast) member.id: member};
    _voices = roleVoices(script.cast);
    _voice.prepare(_lines(script)).ignore();
    try {
      for (final (index, scene) in script.scenes.indexed) {
        await _ready();
        await _guard(_stage.beginScene(index, scene));
        if (index == 0) {
          await _ready();
          await _guard(_stage.open(script.opening));
        }
        final travel = scene.travel;
        if (travel != null) {
          await _ready();
          await Future.wait([
            _guard(_stage.scroll(travel)),
            _steps(travel.during),
          ]);
        }
        await _steps(scene.timeline);
      }
      if (script.scenes.isNotEmpty) {
        await _ready();
        await _guard(_stage.close(script.closing));
      }
    } on Object {
      // After cancel, play ends quietly, whatever the pending port calls did.
      if (!_cancelled) rethrow;
    } finally {
      _ended = true;
    }
  }

  /// Whether the show is held ([pause]).
  bool get paused => _goOn != null;

  /// Holds the show: the stage's clock, the voice's line and the clip playing hold where they
  /// are, and no further step starts until [resume]. Does nothing when already held, after the
  /// show ended or after [cancel].
  void pause() {
    if (paused || _ended || _cancelled) return;
    _goOn = Completer<void>();
    _stage.pause();
    _voice.pause().ignore();
    _playback?.pause().ignore();
  }

  /// Goes on after [pause], from where the show was held. Does nothing when not held.
  void resume() {
    final goOn = _goOn;
    if (goOn == null) return;
    _goOn = null;
    if (_cancelled) return;
    _stage.resume();
    _voice.resume().ignore();
    _playback?.resume().ignore();
    goOn.complete();
  }

  /// Stops the show: stops the voice; after this the runner makes no further port calls and
  /// [play] completes without error.
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _cancelSignal.complete();
    _voice.stop().ignore();
    _playback?.stop().ignore();
  }

  Future<void> _steps(List<TimelineStep> steps) async {
    for (final step in steps) {
      await _step(step);
    }
  }

  Future<void> _step(TimelineStep step) async {
    await _ready();
    switch (step) {
      case SayStep(:final speaker, :final text, :final recording):
        await _say(speaker, text, recording);
      case WaitStep(:final duration):
        await _guard(_stage.wait(duration));
      case TogetherStep(:final steps):
        await Future.wait([for (final child in steps) _step(child)]);
      case EnterStep() || ExitStep() || MoveStep() || GestureStep():
        await _guard(_stage.animate(step));
      case StageEffectStep() ||
            StageEffectEnd() ||
            LookStep() ||
            GlowStep() ||
            FocusStep() ||
            LightStep() ||
            ParticlesStep() ||
            WashStep() ||
            LightingEnd():
        await _guard(_stage.effect(step));
      case OpaqueStep():
        // A step this app version can't play is skipped (ADR-0026, rule 3).
        break;
    }
  }

  /// The show's lines in the order they are spoken (a travel's lines before its scene's).
  List<SpokenLine> _lines(StoryScript script) {
    final lines = <SpokenLine>[];
    void walk(List<TimelineStep> steps) {
      for (final step in steps) {
        switch (step) {
          case SayStep(:final speaker, :final text):
            lines.add(_line(speaker, text));
          case TogetherStep(:final steps):
            walk(steps);
          case _:
        }
      }
    }

    for (final scene in script.scenes) {
      walk(scene.travel?.during ?? const []);
      walk(scene.timeline);
    }
    return lines;
  }

  SpokenLine _line(Speaker speaker, String text) => SpokenLine(
        text: text,
        language: _language,
        speaker: switch (speaker) {
          Narrator() => const NarratorSpeaker(),
          RoleSpeaker(:final role) =>
            RoleLineSpeaker(role.value, voiceShapeOf(_voices[role])),
        },
      );

  Future<void> _say(Speaker speaker, String text, ClipRef? recording) async {
    final (name, role) = switch (speaker) {
      Narrator() => (null, null),
      RoleSpeaker(:final role) => (_cast[role]?.name ?? role.value, role),
    };
    final line = _line(speaker, text);
    // A recording is looked up first: the caption knows how long the line plays, so a long
    // line's pages share that time (plan design-settings-theater, Decision 8).
    final clip = recording == null ? null : await _clipOf(recording);
    _stage.showCaption(Caption(
        speakerName: name,
        text: text,
        role: role,
        length: clip?.playedLength ?? lineLength(text, line.shape.speed)));
    if (clip != null && await _playClip(clip)) {
      _checkCancelled();
      _stage.clearCaption();
      return;
    }
    if (!_voiceFailed) {
      try {
        await _guard(_voice.speak(line));
      } on _Cancelled {
        rethrow;
      } on Object {
        // Any failure of the voice (not only VoiceUnavailable) must not stop the show.
        _voiceFailed = true;
      }
    }
    if (_voiceFailed) {
      _checkCancelled();
      await _guard(_stage.wait(lineLength(text, line.shape.speed)));
    }
    _checkCancelled();
    _stage.clearCaption();
  }

  /// The clip of [recording]; null when there is none or no player (the voice speaks the line
  /// then). Throws [_Cancelled] when the show was cancelled meanwhile.
  Future<Clip?> _clipOf(ClipRef recording) async {
    final clips = _clips;
    if (clips == null || _playback == null) return null;
    Clip? clip;
    try {
      clip = await clips.clip(recording);
    } on Object {
      clip = null;
    }
    _checkCancelled();
    return clip;
  }

  /// Plays [clip]; false when it can't play (the voice speaks the line then). Throws
  /// [_Cancelled] when the show was cancelled meanwhile.
  Future<bool> _playClip(Clip clip) async {
    final playback = _playback;
    if (playback == null) return false;
    try {
      var played = false;
      final playing = playback.play(clip).then((_) => played = true);
      await _guard(Future.any([
        playing,
        _stage.wait(clip.playedLength + clipMargin),
      ]));
      if (!played) playback.stop().ignore();
      return true;
    } on _Cancelled {
      rethrow;
    } on Object {
      return false;
    }
  }

  /// Waits for [work], or less if the show is cancelled meanwhile; throws [_Cancelled] when it was.
  Future<void> _guard(Future<void> work) async {
    await Future.any([work, _cancelSignal.future]);
    _checkCancelled();
  }

  void _checkCancelled() {
    if (_cancelled) throw const _Cancelled();
  }

  /// Throws [_Cancelled] after a cancel; while the show is held, waits until it goes on.
  Future<void> _ready() async {
    _checkCancelled();
    for (var goOn = _goOn; goOn != null; goOn = _goOn) {
      await _guard(goOn.future);
    }
  }
}

/// The shape a script [voice] gives the audio voices (the standard shape for none): the same
/// pitch and speed, within the same bounds ([VoiceLimits] agree with [ScriptLimits]).
VoiceShape voiceShapeOf(Voice? voice) => voice == null
    ? VoiceShape.standard
    : VoiceShape(pitch: voice.pitch, speed: voice.speed);

/// Estimated speaking time of [text] at the voice [speed]: its word count at
/// [ScriptLimits.wordsPerMinute] × [speed]. The same formula as `estimateLength` in
/// `stories/script` (repeated here so that part's public interface stays unchanged).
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
