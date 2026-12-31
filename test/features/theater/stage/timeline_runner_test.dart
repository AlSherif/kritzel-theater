// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/stage/domain/role_voices.dart';
import 'package:kritzel_theater/features/audio/voices/domain/spoken_line.dart';
import 'package:kritzel_theater/features/theater/stage/domain/timeline_runner.dart';

import '../../stories/script/sample_script.dart';
import 'theater_fakes.dart';

ValidScript valid(StoryScript script) => switch (validateScript(script)) {
      ValidScript() && final v => v,
      InvalidScript(:final issues) =>
        throw StateError('invalid test script: ${issues.map((i) => i.kind)}'),
    };

void main() {
  late CallLog log;

  setUp(() => log = CallLog());

  TimelineRunner runner(FakeStage stage, FakeVoice voice,
          {String language = 'en-US'}) =>
      TimelineRunner(stage: stage, voice: voice, language: language);

  test('plays the sample script scene by scene in script order', () async {
    final stage = FakeStage(log);
    await runner(stage, FakeVoice(log)).play(valid(sampleScript()));

    List<String> line(String who, int count) =>
        ['caption $who: ${words(count)}', 'speak ${words(count)}', 'clear'];
    expect(log.calls, [
      'begin 0 meadow',
      ...line('narrator', 10),
      'animate EnterStep hedgehog',
      ...line('Fox', 5),
      ...line('Hedgehog', 5),
      // Together: all children start before any ends.
      'animate MoveStep fox',
      'animate BounceStep hedgehog',
      ...line('narrator', 5),
      'begin 1 village',
      ...line('Fox', 10),
      'animate SpinStep hedgehog',
      'animate ScaleStep fox',
      'animate WiggleStep fox',
      'animate FlipStep hedgehog',
      'wait 1000ms',
      'animate ExitStep hedgehog',
      'begin 2 woods',
      // Travel: the scroll and the `during` steps start together.
      'scroll',
      ...line('narrator', 5),
      'animate BounceStep fox',
      'animate EnterStep hedgehog',
      ...line('Hedgehog', 10),
      'animate EnterStep owl',
      ...line('Owl', 5),
    ]);
  });

  test('skips a step this version can\'t play (ADR-0026)', () async {
    await runner(FakeStage(log), FakeVoice(log)).play(valid(sampleScript()));
    final plain = [...log.calls];
    log = CallLog();
    final script = sampleScript();
    final first = script.scenes.first;
    final opaque = OpaqueStep(JsonExtras(const {'type': 'dance'}));
    final withUnknown = StoryScript(cast: script.cast, scenes: [
      Scene(
        id: first.id,
        transition: first.transition,
        backdrop: first.backdrop,
        onStage: first.onStage,
        travel: first.travel,
        timeline: [
          opaque,
          for (final step in first.timeline)
            if (step is TogetherStep)
              TogetherStep([...step.steps, opaque])
            else
              step,
        ],
      ),
      ...script.scenes.skip(1),
    ]);
    await runner(FakeStage(log), FakeVoice(log)).play(valid(withUnknown));
    expect(log.calls, plain);
  });

  test('starts the step after a line only when the line has been spoken',
      () async {
    final voice = FakeVoice(log, manual: true);
    final done = runner(FakeStage(log), voice).play(valid(oneScene(timeline: [
      const SayStep(RoleSpeaker(fox), 'Hello'),
      const EnterStep(hedgehog, right),
    ])));
    await pumpEventQueue();
    expect(log.calls, ['begin 0 s', 'caption Fox: Hello', 'speak Hello']);

    voice.lines.single.done.complete();
    await done;
    expect(log.calls.skip(3), ['clear', 'animate EnterStep hedgehog']);
    expect(log.entries.indexOf('clear'),
        greaterThan(log.entries.indexOf('done speak Hello')));
  });

  test('narrator and role captions and voices', () async {
    final stage = FakeStage(log);
    final voice = FakeVoice(log);
    await runner(stage, voice, language: 'de-DE')
        .play(valid(oneScene(timeline: [
      const SayStep(Narrator(), 'Once upon a time'),
      const SayStep(RoleSpeaker(hedgehog), 'Hello from offstage'),
      const SayStep(RoleSpeaker(fox), 'Hi'),
    ])));

    // Each caption carries how long its line takes (the pages turn by it).
    expect([
      for (final c in stage.captions) (c.speakerName, c.text, c.role)
    ], const [
      (null, 'Once upon a time', null),
      ('Hedgehog', 'Hello from offstage', hedgehog),
      ('Fox', 'Hi', fox),
    ]);
    expect(stage.captions.first.length, lineLength('Once upon a time', 1));
    expect(stage.captions.every((c) => c.length! > Duration.zero), isTrue);
    expect(stage.captions.first.role, isNull);
    expect(
      [for (final l in voice.lines) (l.text, l.language, l.pitch, l.speed)],
      [
        ('Once upon a time', 'de-DE', 1.0, 1.0),
        ('Hello from offstage', 'de-DE', 0.8, 0.5),
        ('Hi', 'de-DE', 1.0, 1.0),
      ],
    );
    expect([for (final l in voice.lines) l.narrator], [true, false, false]);
  });

  test('the voice prepares the show\'s lines once, in order, before the first',
      () async {
    final voice = FakeVoice(log);
    await runner(FakeStage(log), voice, language: 'de-DE').play(valid(oneScene(
      onStage: const [],
      travel: Travel(
        tile: CanvasBackdrop(),
        screens: 1,
        during: const [SayStep(Narrator(), 'On the way')],
      ),
      timeline: [
        const SayStep(RoleSpeaker(fox), 'Hi'),
        TogetherStep(const [
          SayStep(RoleSpeaker(hedgehog), 'Me too'),
          WaitStep(Duration(seconds: 1)),
        ]),
      ],
    )));

    expect(voice.prepared, hasLength(1));
    expect(voice.prepared.single, [
      const SpokenLine(
          text: 'On the way', language: 'de-DE', speaker: NarratorSpeaker()),
      SpokenLine(
          text: 'Hi',
          language: 'de-DE',
          speaker: RoleLineSpeaker(fox.value, VoiceShape.standard)),
      SpokenLine(
          text: 'Me too',
          language: 'de-DE',
          speaker: RoleLineSpeaker(
              hedgehog.value, const VoiceShape(pitch: 0.8, speed: 0.5))),
    ]);
  });

  test('roles with the standard voice sound different; the narrator does not',
      () async {
    const badger = RoleId('badger');
    final voice = FakeVoice(log);
    await runner(FakeStage(log), voice).play(valid(oneScene(
      cast: const [
        foxMember,
        CastMember(id: badger, name: 'Badger', figure: FigureRef('f-b')),
        hedgehogMember,
      ],
      timeline: const [
        SayStep(Narrator(), 'Once'),
        SayStep(RoleSpeaker(fox), 'Hi'),
        SayStep(RoleSpeaker(badger), 'Hey'),
        SayStep(RoleSpeaker(hedgehog), 'Ho'),
      ],
    )));

    expect([
      for (final l in voice.lines) (l.pitch, l.speed)
    ], [
      (1.0, 1.0),
      (defaultRoleVoices[0].pitch, defaultRoleVoices[0].speed),
      (defaultRoleVoices[1].pitch, defaultRoleVoices[1].speed),
      (0.8, 0.5),
    ]);
    expect(voice.lines[1].pitch, isNot(voice.lines[2].pitch));
  });

  test('a together step starts all children and ends after the last one',
      () async {
    final stage = FakeStage(log, manual: true);
    final voice = FakeVoice(log, manual: true);
    final done = runner(stage, voice).play(valid(oneScene(
      onStage: const [
        Placement(role: fox, at: left),
        Placement(role: hedgehog, at: right),
      ],
      timeline: [
        TogetherStep([
          const MoveStep(fox, middle),
          const BounceStep(hedgehog),
          const SayStep(Narrator(), 'Look'),
        ]),
        const WaitStep(Duration(seconds: 1)),
      ],
    )));
    await pumpEventQueue();
    stage.finish('begin 0 s');
    await pumpEventQueue();
    expect(log.calls.skip(1), [
      'animate MoveStep fox',
      'animate BounceStep hedgehog',
      'caption narrator: Look',
      'speak Look',
    ]);

    stage.finish('animate MoveStep fox');
    voice.lines.single.done.complete();
    await pumpEventQueue();
    expect(log.calls, isNot(contains('wait 1000ms')));

    stage.finish('animate BounceStep hedgehog');
    await pumpEventQueue();
    expect(log.calls.last, 'wait 1000ms');
    stage.finish('wait 1000ms');
    await done;
  });

  group('a travel', () {
    StoryScript travelScript() => oneScene(
          travel: Travel(
            tile: Backdrop.paper,
            screens: 1,
            travellers: const [fox],
            during: [
              const SayStep(Narrator(), 'On the way'),
              const BounceStep(fox),
            ],
          ),
          timeline: const [WaitStep(Duration(seconds: 1))],
        );

    test('starts its scroll and its during steps together', () async {
      final stage = FakeStage(log, manual: true);
      runner(stage, FakeVoice(log)).play(valid(travelScript())).ignore();
      await pumpEventQueue();
      stage.finish('begin 0 s');
      await pumpEventQueue();
      expect(log.calls.skip(1).take(3),
          ['scroll', 'caption narrator: On the way', 'speak On the way']);
    });

    test('ends only after the scroll, even when the during steps ended',
        () async {
      final stage = FakeStage(log, manual: true);
      final done = runner(stage, FakeVoice(log)).play(valid(travelScript()));
      await pumpEventQueue();
      stage.finish('begin 0 s');
      await pumpEventQueue();
      stage.finish('animate BounceStep fox');
      await pumpEventQueue();
      expect(log.calls, isNot(contains('wait 1000ms')));

      stage.finish('scroll');
      await pumpEventQueue();
      expect(log.calls.last, 'wait 1000ms');
      stage.finish('wait 1000ms');
      await done;
    });

    test('ends only after the during steps, even when the scroll ended',
        () async {
      final stage = FakeStage(log, manual: true);
      final done = runner(stage, FakeVoice(log)).play(valid(travelScript()));
      await pumpEventQueue();
      stage.finish('begin 0 s');
      await pumpEventQueue();
      stage.finish('scroll');
      await pumpEventQueue();
      expect(log.calls, isNot(contains('wait 1000ms')));

      stage.finish('animate BounceStep fox');
      await pumpEventQueue();
      expect(log.calls.last, 'wait 1000ms');
      stage.finish('wait 1000ms');
      await done;
    });
  });

  test(
      'a failing voice falls back to waiting the line length, '
      'for the rest of the run', () async {
    final voice = FakeVoice(log, failing: true);
    await runner(FakeStage(log), voice).play(valid(oneScene(timeline: [
      SayStep(const RoleSpeaker(fox), words(5)),
      SayStep(const RoleSpeaker(hedgehog), words(5)),
    ])));

    expect(log.calls, [
      'begin 0 s',
      'caption Fox: ${words(5)}',
      'speak ${words(5)}',
      'wait 2000ms', // 5 words at 150 words per minute
      'clear',
      'caption Hedgehog: ${words(5)}',
      'wait 4000ms', // the hedgehog speaks at speed 0.5; the voice isn't asked again
      'clear',
    ]);
    expect(voice.lines, hasLength(1));
  });

  test('lineLength repeats the script length formula', () {
    expect(lineLength(words(10), 1.0), const Duration(seconds: 4));
    expect(lineLength(words(10), 2.0), const Duration(seconds: 2));
    expect(lineLength('  ', 1.0), Duration.zero);
    expect(lineLength(words(5), 0), const Duration(seconds: 2));
  });

  group('cancel', () {
    test('during a line stops the voice; no port call follows', () async {
      final voice = FakeVoice(log, manual: true);
      final theRunner = runner(FakeStage(log), voice);
      final done = theRunner.play(valid(oneScene(timeline: [
        const SayStep(RoleSpeaker(fox), 'Hello'),
        const EnterStep(hedgehog, right),
      ])));
      await pumpEventQueue();
      expect(log.calls.last, 'speak Hello');

      theRunner.cancel();
      await done;
      await pumpEventQueue();
      expect(voice.stops, 1);
      expect(log.calls.last, 'stop');
    });

    test('during a visual that never ends completes play at once', () async {
      final stage = FakeStage(log, manual: true);
      final theRunner = runner(stage, FakeVoice(log));
      final done = theRunner.play(valid(oneScene()));
      await pumpEventQueue();
      expect(log.calls, ['begin 0 s']);

      theRunner.cancel();
      await done;
      stage.finish('begin 0 s');
      await pumpEventQueue();
      expect(log.calls, ['begin 0 s', 'stop']);
    });

    test('ignores a stage error that arrives after it', () async {
      final stage = FakeStage(log, manual: true);
      final theRunner = runner(stage, FakeVoice(log));
      final done = theRunner.play(valid(oneScene()));
      await pumpEventQueue();
      theRunner.cancel();
      stage.pending.remove('begin 0 s')!.completeError(StateError('late'));
      await done;
    });

    test('before play makes play end without port calls', () async {
      final theRunner = runner(FakeStage(log), FakeVoice(log))..cancel();
      await theRunner.play(valid(oneScene()));
      expect(log.calls, ['stop']);
    });
  });

  test('a stage error propagates out of play', () async {
    final stage = FakeStage(log, failOn: 'animate EnterStep hedgehog');
    await expectLater(
      runner(stage, FakeVoice(log)).play(valid(oneScene(timeline: [
        const EnterStep(hedgehog, right),
        const WaitStep(Duration(seconds: 1)),
      ]))),
      throwsStateError,
    );
    expect(log.calls, isNot(contains('wait 1000ms')));
  });

  test('a runner plays only once', () async {
    final theRunner = runner(FakeStage(log), FakeVoice(log));
    await theRunner.play(valid(oneScene()));
    await expectLater(theRunner.play(valid(oneScene())), throwsStateError);
  });
}
