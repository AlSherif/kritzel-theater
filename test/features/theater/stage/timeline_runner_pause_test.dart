// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/stage/domain/timeline_runner.dart';

import '../../stories/script/sample_script.dart';
import 'runner_effects_clips_test.dart' show FakeClips, FakePlayback;
import 'theater_fakes.dart';
import 'timeline_runner_test.dart' show valid;
import 'package:kritzel_theater/features/audio/audio.dart'
    show Clip, ClipFormat;

/// The runner's pause (plan player-pause): the show holds at the gate before every port call,
/// and the stage, the voice and the clip player hold themselves.
void main() {
  late CallLog log;
  setUp(() => log = CallLog());

  final twoLines = oneScene(timeline: const [
    SayStep(RoleSpeaker(fox), 'One'),
    WaitStep(Duration(seconds: 1)),
    SayStep(RoleSpeaker(fox), 'Two'),
  ]);

  test('pause holds the next step and the three ports; resume goes on',
      () async {
    final stage = FakeStage(log);
    final voice = FakeVoice(log, manual: true);
    final playback = FakePlayback(log);
    final runner = TimelineRunner(
        stage: stage,
        voice: voice,
        language: 'en',
        clips: FakeClips(const {}),
        playback: playback);
    final play = runner.play(valid(twoLines));
    await pumpEventQueue();
    expect(log.calls.last, 'speak One');

    runner.pause();
    runner.pause(); // a second pause does nothing
    expect(runner.paused, isTrue);
    expect(stage.paused, isTrue);
    expect((voice.pauses, playback.pauses), (1, 1));

    // The line ends while held: the next step waits.
    voice.lines.single.done.complete();
    await pumpEventQueue();
    expect(log.calls.last, 'clear');

    runner.resume();
    runner.resume(); // a second resume does nothing
    expect(runner.paused, isFalse);
    expect(stage.paused, isFalse);
    expect((voice.resumes, playback.resumes), (1, 1));
    await pumpEventQueue();
    expect(log.calls.last, 'speak Two');
    voice.lines.last.done.complete();
    await play;
    expect(log.calls, [
      'begin 0 s',
      'caption Fox: One',
      'speak One',
      'pause stage',
      'pause voice',
      'pause clip',
      'clear',
      'resume stage',
      'resume voice',
      'resume clip',
      'wait 1000ms',
      'caption Fox: Two',
      'speak Two',
      'clear',
    ]);
  });

  test('a pause before play holds the show before its first scene', () async {
    final stage = FakeStage(log);
    final runner =
        TimelineRunner(stage: stage, voice: FakeVoice(log), language: 'en');
    runner.pause();
    final play = runner.play(valid(twoLines));
    await pumpEventQueue();
    expect(log.calls, ['pause stage', 'pause voice']);
    runner.resume();
    await play;
    expect(log.calls.last, 'clear');
    expect(log.calls, contains('speak Two'));
  });

  test('cancel while held ends play quietly; resume after it does nothing',
      () async {
    final stage = FakeStage(log);
    final voice = FakeVoice(log, manual: true);
    final runner = TimelineRunner(stage: stage, voice: voice, language: 'en');
    final play = runner.play(valid(twoLines));
    await pumpEventQueue();
    runner.pause();
    runner.cancel();
    await play;
    final calls = log.calls.length;
    runner.resume();
    expect(log.calls.length, calls);
    expect(voice.stops, 1);
    expect(log.calls, isNot(contains('speak Two')));
  });

  test('a pause after the end or after cancel is ignored', () async {
    final stage = FakeStage(log);
    final runner =
        TimelineRunner(stage: stage, voice: FakeVoice(log), language: 'en');
    await runner.play(valid(twoLines));
    runner.pause();
    expect(runner.paused, isFalse);
    expect(stage.paused, isFalse);

    final cancelled =
        TimelineRunner(stage: stage, voice: FakeVoice(log), language: 'en')
          ..cancel();
    cancelled.pause();
    expect(cancelled.paused, isFalse);
  });

  test('a held stage wait (a line without a voice) holds the show', () async {
    final stage = FakeStage(log, manual: true);
    final runner = TimelineRunner(
        stage: stage, voice: FakeVoice(log, failing: true), language: 'en');
    final play = runner.play(valid(oneScene(timeline: const [
      SayStep(Narrator(), 'Once upon a time'),
      SayStep(Narrator(), 'The end'),
    ])));
    await pumpEventQueue();
    stage.finish('begin 0 s');
    await pumpEventQueue();
    final wait = stage.pending.keys.single;
    expect(wait, startsWith('wait '));
    runner.pause();
    // The stage's wait ends (in the app only after the stage goes on): the next line waits.
    stage.finish(wait);
    await pumpEventQueue();
    expect(log.calls.last, 'clear');
    runner.resume();
    await pumpEventQueue();
    expect(log.calls, contains('caption narrator: The end'));
    stage.finish(stage.pending.keys.single);
    await play;
  });

  test('a recorded line held mid-clip holds the player', () async {
    final stage = FakeStage(log, manual: true);
    final playback = FakePlayback(log, manual: true);
    final runner = TimelineRunner(
        stage: stage,
        voice: FakeVoice(log),
        language: 'en',
        clips: FakeClips(const {
          'c1': Clip(
              path: '/clips/c1.m4a',
              format: ClipFormat.m4a,
              duration: Duration(seconds: 2))
        }),
        playback: playback);
    final play = runner.play(valid(oneScene(timeline: const [
      SayStep(RoleSpeaker(fox), 'Hello', recording: ClipRef('c1')),
    ])));
    await pumpEventQueue();
    stage.finish('begin 0 s');
    await pumpEventQueue();
    expect(log.calls, contains('play /clips/c1.m4a'));
    runner.pause();
    expect(playback.pauses, 1);
    runner.resume();
    expect(playback.resumes, 1);
    playback.playing!.complete();
    await play;
    expect(log.calls.last, 'clear');
  });
}
