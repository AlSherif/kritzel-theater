// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'sample_script.dart';

Duration ms(int milliseconds) => Duration(milliseconds: milliseconds);

/// The story's default opening and closing, counted once for a script with scenes.
final frame = Change.opening.duration + Change.closing.duration;

/// One scene, so only the given steps count (without the opening and the closing).
Duration lengthOf(List<TimelineStep> timeline, {Travel? travel}) =>
    estimateLength(
        oneScene(transition: const Cut(), timeline: timeline, travel: travel)) -
    frame;

void main() {
  test('the sample adds up transitions, travel and steps', () {
    expect(estimateLength(sampleScript()), ms(46800));
  });

  test('an empty script has no length', () {
    expect(estimateLength(StoryScript(cast: const [], scenes: const [])),
        Duration.zero);
  });

  test('a line counts its words at 150 per minute', () {
    expect(
        lengthOf([SayStep(const Narrator(), '  one  two\nthree ')]), ms(1200));
    expect(lengthOf([SayStep(const Narrator(), '   ')]), Duration.zero);
  });

  test('the speaker\'s voice speed scales a line; unknown roles speak at 1.0',
      () {
    const fast = CastMember(
        id: fox, name: 'Fox', figure: FigureRef('f'), voice: Voice(speed: 2.0));
    Duration line(RoleId role) =>
        estimateLength(oneScene(
          cast: const [fast],
          transition: const Cut(),
          timeline: [SayStep(RoleSpeaker(role), words(10))],
        )) -
        frame;
    expect(line(fox), ms(2000));
    expect(line(ghost), ms(4000));
  });

  test('a recording does not change the estimate', () {
    expect(
      lengthOf([
        SayStep(const Narrator(), words(10), recording: const ClipRef('m1'))
      ]),
      ms(4000),
    );
  });

  test('steps take their duration; a together group its longest child', () {
    expect(
      lengthOf([
        const EnterStep(hedgehog, right),
        const WaitStep(Duration(seconds: 2)),
        const FlipStep(fox),
        TogetherStep([
          const MoveStep(fox, middle),
          const SpinStep(hedgehog, duration: Duration(seconds: 3)),
          SayStep(const Narrator(), words(5)),
        ]),
      ]),
      ms(1500 + 2000 + 300 + 3000),
    );
  });

  test('transitions add their duration; a cut adds none', () {
    // The second scene's transition counts; the first scene's is covered by the opening.
    Duration withTransition(SceneTransition transition) {
      final one = oneScene(timeline: const [WaitStep(Duration.zero)]);
      final second = one.scenes.single.copyWith(transition: transition);
      return estimateLength(one.copyWith(scenes: [
            one.scenes.single.copyWith(transition: const Pan()),
            second,
          ])) -
          frame;
    }

    expect(withTransition(const Cut()), Duration.zero);
    expect(withTransition(Change.between), ms(1100));
    expect(withTransition(const Change(pace: ChangePace.quick)), ms(600));
    expect(withTransition(const Change(pace: ChangePace.slow)), ms(1800));
    expect(withTransition(const Pan()), ms(2000));
  });

  test('the length limits leave the opening and the closing out', () {
    final script = sampleScript();
    expect(lengthForLimits(script), estimateLength(script) - frame);
    expect(lengthForLimits(StoryScript(cast: const [], scenes: const [])),
        Duration.zero);
  });

  test('the opening and the closing count by their pace, once per story', () {
    final one = oneScene(transition: const Cut(), timeline: const []);
    expect(estimateLength(one), ms(1100 + 1800));
    expect(
        estimateLength(one.copyWith(
            opening: const Change(pace: ChangePace.quick),
            closing: const Change(pace: ChangePace.normal))),
        ms(600 + 1100));
    expect(estimateLength(one.copyWith(scenes: const [])), Duration.zero);
  });

  test('a look takes its pace; the other lighting steps take none', () {
    expect(
      lengthOf([
        const LookStep(weather: LookIds.rainy),
        const LookStep(time: LookIds.night, pace: ChangePace.quick),
        const GlowStep(RoleTarget(fox)),
        const FocusStep(RoleTarget(fox)),
        const LightStep(LightSourceTarget(LookId('lamp')), RoleTarget(fox)),
        const ParticlesStep(ParticlesKind.magic, from: RoleTarget(fox)),
        WashStep(WashSpec()),
        const LightingEnd(),
        const StageEffectStep(StageEffectKind.thunder),
        const StageEffectStep(StageEffectKind.rainbow),
      ]),
      // 1.1 + 0.6 + 1 (thunder) + 1 (rainbow fades in)
      ms(1100 + 600 + 1000 + 1000),
    );
  });

  group('travel', () {
    test('defaults to three seconds per screen', () {
      expect(Travel(tile: Backdrop.paper, screens: 3).duration, ms(9000));
    });

    test('counts the scroll when it is longer than the during steps', () {
      final travel = Travel(
        tile: Backdrop.paper,
        screens: 2,
        during: [SayStep(const Narrator(), words(5))],
      );
      expect(lengthOf(const [WaitStep(Duration(seconds: 1))], travel: travel),
          ms(6000 + 1000));
    });

    test('counts the during steps when they are longer than the scroll', () {
      final travel = Travel(
        tile: Backdrop.paper,
        screens: 1,
        duration: const Duration(seconds: 2),
        during: [
          SayStep(const Narrator(), words(10)),
          const BounceStep(fox),
        ],
      );
      expect(lengthOf(const [WaitStep(Duration(seconds: 1))], travel: travel),
          ms(4000 + 1000 + 1000));
    });
  });

  test('an impossible voice speed counts as 1.0 instead of breaking', () {
    for (final speed in [0.0, -1.0, double.nan]) {
      final script = oneScene(
        cast: [
          CastMember(
              id: fox,
              name: 'Fox',
              figure: const FigureRef('f'),
              voice: Voice(speed: speed)),
        ],
        transition: const Cut(),
        timeline: [SayStep(const RoleSpeaker(fox), words(10))],
      );
      expect(estimateLength(script) - frame, ms(4000), reason: 'speed $speed');
    }
  });

  test(
      'effects: a sparkle its burst, a lasting effect its fade-in, an end none',
      () {
    expect(
      lengthOf(const [
        StageEffectStep(StageEffectKind.sparkle),
        StageEffectStep(StageEffectKind.sparkle,
            duration: Duration(milliseconds: 500)),
        StageEffectStep(StageEffectKind.night, duration: Duration(seconds: 30)),
        StageEffectEnd(),
        FigureEffectStep(fox, FigureEffectKind.bow),
        FigureEffectStep(fox, FigureEffectKind.rest,
            duration: Duration(milliseconds: 100)),
        TransformStep(fox, FigureRef('f-frog')),
      ]),
      // 2.4 + 0.5 + 1 + 0 + 1.3 + 0.1 + 1.2
      ms(6500),
    );
  });
}
