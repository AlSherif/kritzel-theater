// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/theater/stage/domain/theater_clips.dart';
import 'package:kritzel_theater/features/theater/stage/domain/timeline_runner.dart';

import '../../stories/script/sample_script.dart';
import 'theater_fakes.dart';
import 'timeline_runner_test.dart' show valid;

/// Clips by id; a missing id resolves to null, [failing] ids throw.
class FakeClips implements TheaterClips {
  FakeClips(this.clips, {this.failing = const {}});

  final Map<String, Clip> clips;
  final Set<String> failing;

  @override
  Future<Clip?> clip(ClipRef clip) async {
    if (failing.contains(clip.id)) throw StateError('unreadable');
    return clips[clip.id];
  }
}

/// A playback that logs its clips; [manual] leaves them playing until the test ends them,
/// [failing] throws [PlaybackUnavailable].
class FakePlayback implements AudioPlayback {
  FakePlayback(this.log, {this.manual = false, this.failing = false});

  final CallLog log;
  final bool manual;
  final bool failing;
  Completer<void>? playing;
  var stops = 0;

  @override
  Future<void> play(Clip clip) {
    log.add('play ${clip.path}');
    if (failing) return Future.error(const PlaybackUnavailable('no output'));
    if (!manual) return Future.value();
    return (playing = Completer<void>()).future;
  }

  @override
  Future<void> stop() async {
    stops++;
    log.add('stop clip');
    final current = playing;
    if (current != null && !current.isCompleted) current.complete();
  }

  var pauses = 0;
  var resumes = 0;

  @override
  Future<void> pause() async {
    pauses++;
    log.add('pause clip');
  }

  @override
  Future<void> resume() async {
    resumes++;
    log.add('resume clip');
  }
}

const _clip = Clip(
    path: '/clips/hello.m4a',
    format: ClipFormat.m4a,
    duration: Duration(seconds: 2));

void main() {
  late CallLog log;

  setUp(() => log = CallLog());

  StoryScript recorded(String id) => oneScene(timeline: [
        SayStep(const RoleSpeaker(fox), 'Hello', recording: ClipRef(id)),
      ]);

  group('stage and figure effects', () {
    test(
        'stage effects go to effect, figure effects and transformations to '
        'animate', () async {
      final stage = FakeStage(log);
      await TimelineRunner(stage: stage, voice: FakeVoice(log), language: 'en')
          .play(valid(oneScene(timeline: [
        StageEffectStep(EffectIds.dayToNight),
        TogetherStep(const [
          FigureEffectStep(fox, EffectIds.figureBow),
          StageEffectStep(EffectIds.magicSparkle, target: fox),
        ]),
        const TransformStep(fox, FigureRef('f-frog')),
        const StageEffectEnd(effect: EffectIds.dayToNight),
        const StageEffectEnd(),
      ])));
      expect(log.calls, [
        'begin 0 s',
        'effect transition:day-to-night',
        'animate FigureEffectStep fox',
        'effect magic:sparkle',
        'animate TransformStep fox',
        'effect end transition:day-to-night',
        'effect end all',
      ]);
    });
  });

  group('recorded lines', () {
    test('a line whose clip resolves plays it instead of the voice', () async {
      final stage = FakeStage(log);
      final voice = FakeVoice(log);
      final playback = FakePlayback(log);
      await TimelineRunner(
        stage: stage,
        voice: voice,
        language: 'en',
        clips: FakeClips({'c1': _clip}),
        playback: playback,
      ).play(valid(recorded('c1')));
      expect(log.calls, [
        'begin 0 s',
        'caption Fox: Hello',
        'play /clips/hello.m4a',
        // The timeout: the clip's length plus the margin, on the stage clock.
        'wait 3000ms',
        'clear',
      ]);
      expect(voice.lines, isEmpty);
      expect(playback.stops, 0);
    });

    test('a missing, unreadable or unplayable clip is spoken by the voice',
        () async {
      for (final (clips, playback) in [
        (FakeClips(const {}), FakePlayback(log)),
        (FakeClips(const {}, failing: {'c1'}), FakePlayback(log)),
        (FakeClips({'c1': _clip}), FakePlayback(log, failing: true)),
      ]) {
        final voice = FakeVoice(log);
        await TimelineRunner(
          stage: FakeStage(log),
          voice: voice,
          language: 'en',
          clips: clips,
          playback: playback,
        ).play(valid(recorded('c1')));
        expect(voice.lines.map((l) => l.text), ['Hello']);
      }
    });

    test('without clips every line is spoken', () async {
      final voice = FakeVoice(log);
      await TimelineRunner(stage: FakeStage(log), voice: voice, language: 'en')
          .play(valid(recorded('c1')));
      expect(voice.lines.map((l) => l.text), ['Hello']);
    });

    test('a clip that outlasts its duration and the margin is stopped',
        () async {
      final stage = FakeStage(log, manual: true);
      final playback = FakePlayback(log, manual: true);
      final play = TimelineRunner(
        stage: stage,
        voice: FakeVoice(log),
        language: 'en',
        clips: FakeClips({'c1': _clip}),
        playback: playback,
      ).play(valid(recorded('c1')));
      await pumpEventQueue();
      stage.finish('begin 0 s');
      await pumpEventQueue();
      expect(log.calls.last, 'wait 3000ms');
      stage.finish('wait 3000ms');
      await play;
      expect(playback.stops, 1);
      expect(log.calls.last, 'clear');
    });

    test('cancel stops a playing clip', () async {
      final stage = FakeStage(log, manual: true);
      final playback = FakePlayback(log, manual: true);
      final runner = TimelineRunner(
        stage: stage,
        voice: FakeVoice(log),
        language: 'en',
        clips: FakeClips({'c1': _clip}),
        playback: playback,
      );
      final play = runner.play(valid(recorded('c1')));
      await pumpEventQueue();
      stage.finish('begin 0 s');
      await pumpEventQueue();
      runner.cancel();
      await play;
      expect(playback.stops, 1);
      expect(log.calls, isNot(contains('clear')));
    });
  });
}
