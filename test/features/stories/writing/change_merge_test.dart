// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/domain/script_author.dart'
    show sentPart, sentToWriter;
import 'package:kritzel_theater/features/stories/writing/writing.dart';

void main() {
  const a = CastMember(id: RoleId('a'), name: 'A', figure: FigureRef('fa'));
  const b = CastMember(id: RoleId('b'), name: 'B', figure: FigureRef('fb'));
  Scene scene(String id, RoleId role, String line) =>
      Scene(id: id, timeline: [SayStep(RoleSpeaker(role), line)]);
  final s1 = scene('s1', a.id, 'one');
  final s2 = scene('s2', b.id, 'two');
  final s3 = scene('s3', a.id, 'three');
  final current = StoryScript(cast: [a, b], scenes: [s1, s2, s3]);

  test('untouched scenes are kept as they are, changed ones replaced', () {
    final changed = scene('s2', b.id, 'two, louder');
    final merged = mergeChangedScenes(current,
        order: const [
          SceneEntry.existing('s1'),
          SceneEntry.existing('s2'),
          SceneEntry.existing('s3'),
        ],
        changed: {'s2': changed},
        cast: const [],
        mood: StoryMood.calm,
        style: StoryStyle.crayon);
    expect(merged.scenes, hasLength(3));
    expect(identical(merged.scenes[0], s1), isTrue);
    expect(identical(merged.scenes[1], changed), isTrue);
    expect(identical(merged.scenes[2], s3), isTrue);
    expect(merged.mood, StoryMood.calm);
    expect(merged.style, StoryStyle.crayon);
    expect(merged.cast.map((c) => c.id), [a.id, b.id]);
  });

  test('a changed scene keeps the look the writer doesn\'t stage yet', () {
    final looked = s2.copyWith(look: SceneLook(weather: LookIds.rainy));
    final changed = scene('s2', b.id, 'two, louder');
    final merged =
        mergeChangedScenes(current.copyWith(scenes: [s1, looked, s3]),
            order: const [
              SceneEntry.existing('s1'),
              SceneEntry.existing('s2'),
              SceneEntry.existing('s3'),
            ],
            changed: {'s2': changed},
            cast: const [],
            mood: StoryMood.calm,
            style: StoryStyle.crayon);
    expect(merged.scenes[1].look.weather, LookIds.rainy);
    expect(merged.scenes[1].timeline, changed.timeline);
  });

  test('a new scene is inserted where the order puts it, a removed one dropped',
      () {
    const c = CastMember(id: RoleId('c'), name: 'C', figure: FigureRef('fc'));
    final added = scene('new_1', c.id, 'hello');
    final merged = mergeChangedScenes(current,
        order: [
          const SceneEntry.existing('s1'),
          SceneEntry.written(added),
          const SceneEntry.existing('s3'),
        ],
        changed: const {},
        cast: const [c],
        mood: StoryMood.cheerful,
        style: StoryStyle.paper);
    expect(merged.scenes.map((s) => s.id), ['s1', 'new_1', 's3']);
    expect(identical(merged.scenes[0], s1), isTrue);
    // b plays only in the dropped scene: it leaves the cast; c joins.
    expect(merged.cast.map((m) => m.id), [a.id, c.id]);
  });

  test('a renamed role takes the answer\'s member; an unknown id is left out',
      () {
    const renamed =
        CastMember(id: RoleId('a'), name: 'Anna', figure: FigureRef('fa'));
    final merged = mergeChangedScenes(current,
        order: const [SceneEntry.existing('s1'), SceneEntry.existing('gone')],
        changed: const {},
        cast: const [renamed],
        mood: StoryMood.cheerful,
        style: StoryStyle.paper);
    expect(merged.scenes.map((s) => s.id), ['s1']);
    expect(merged.cast.single.name, 'Anna');
  });

  test('a role only a step this version can\'t read names stays in the cast',
      () {
    // ADR-0026: the opaque step may need `b`; a change round of another scene keeps it.
    final kept = Scene(id: 's2', timeline: [
      OpaqueStep(JsonExtras(const {
        'type': 'dance',
        'with': {
          'roles': ['b']
        },
      })),
    ]);
    final withOpaque = StoryScript(cast: [a, b], scenes: [s1, kept]);
    expect(rolesOf(kept), contains(b.id));
    final merged = mergeChangedScenes(withOpaque,
        order: const [SceneEntry.existing('s1'), SceneEntry.existing('s2')],
        changed: {'s1': scene('s1', a.id, 'one, again')},
        cast: const [],
        mood: StoryMood.cheerful,
        style: StoryStyle.paper);
    expect(merged.cast.map((c) => c.id), [a.id, b.id]);
  });

  group('what the writer can\'t stage yet survives a change round', () {
    StoryScript merge(Scene old, Scene changed) =>
        mergeChangedScenes(StoryScript(cast: [a, b], scenes: [s1, old]),
            order: const [SceneEntry.existing('s1'), SceneEntry.existing('s2')],
            changed: {'s2': changed},
            cast: const [],
            mood: StoryMood.cheerful,
            style: StoryStyle.paper);

    test('the scene change: the answer\'s plain fade keeps the old change', () {
      const iris = Change(
          kind: ChangeKind.iris,
          pace: ChangePace.slow,
          colour: ChangeColour.black,
          at: StagePoint(0.3, 0.4));
      final old = s2.copyWith(transition: iris);
      final faded = scene('s2', b.id, 'two, louder')
          .copyWith(transition: const Change(colour: ChangeColour.paper));
      expect(merge(old, faded).scenes[1].transition, iris);
      // A cut or a pan the writer picked stays.
      final cut = scene('s2', b.id, 'two').copyWith(transition: const Cut());
      expect(merge(old, cut).scenes[1].transition, const Cut());
    });

    test('lighting steps, thunder and the rainbow go back where they stood',
        () {
      final glow = GlowStep(RoleTarget(b.id));
      const thunder = StageEffectStep(StageEffectKind.thunder);
      const end = LightingEnd();
      final old = Scene(id: 's2', timeline: [
        glow,
        SayStep(RoleSpeaker(b.id), 'two'),
        TogetherStep([SayStep(RoleSpeaker(b.id), 'and'), thunder]),
        end,
      ]);
      final answer = Scene(id: 's2', timeline: [
        SayStep(RoleSpeaker(b.id), 'two, louder'),
        SayStep(RoleSpeaker(b.id), 'and'),
      ]);
      final steps = merge(old, answer).scenes[1].timeline;
      expect(steps.map((s) => s.runtimeType), [
        GlowStep,
        SayStep,
        StageEffectStep,
        SayStep,
        LightingEnd,
      ]);
      expect(identical(steps[0], glow), isTrue);
      expect(identical(steps[2], thunder), isTrue);
      expect(identical(steps[4], end), isTrue);
    });

    test('a stage effect keeps its variant by kind and order', () {
      final old = Scene(id: 's2', timeline: [
        const StageEffectStep(StageEffectKind.rain,
            variant: LookId('rain.drizzle')),
        SayStep(RoleSpeaker(b.id), 'two'),
      ]);
      final answer = Scene(id: 's2', timeline: [
        const StageEffectStep(StageEffectKind.rain, intensity: 0.9),
        SayStep(RoleSpeaker(b.id), 'two, wetter'),
      ]);
      final rain =
          merge(old, answer).scenes[1].timeline.first as StageEffectStep;
      expect(rain.variant, const LookId('rain.drizzle'));
      expect(rain.intensity, 0.9);
    });

    test('a scene without held steps or variants is the answer itself', () {
      final answer = scene('s2', b.id, 'two, louder');
      expect(identical(merge(s2, answer).scenes[1], answer), isTrue);
    });
  });

  test(
      'a change round sends no together of one and holds back what it can\'t stage',
      () {
    final line = SayStep(RoleSpeaker(b.id), 'and');
    expect(sentPart(TogetherStep([line, GlowStep(RoleTarget(b.id))])), line);
    expect(sentPart(TogetherStep([const LightingEnd(), const LightingEnd()])),
        isNull);
    final both = TogetherStep([line, const BounceStep(RoleId('b'))]);
    expect(identical(sentPart(both), both), isTrue);
    final three = sentPart(TogetherStep([
      line,
      const BounceStep(RoleId('b')),
      const StageEffectStep(StageEffectKind.rainbow),
    ]));
    expect((three as TogetherStep).steps, hasLength(2));
    expect(
        sentToWriter(const StageEffectEnd(StageEffectKind.thunder)), isFalse);
    expect(sentToWriter(const StageEffectStep(StageEffectKind.rain)), isTrue);
  });

  test('rolesOf finds every role a scene uses', () {
    final s = Scene(id: 'x', onStage: const [
      Placement(role: RoleId('p'), at: StagePoint(0.5, 0.9)),
    ], timeline: [
      TogetherStep([
        const MoveStep(RoleId('m'), StagePoint(0.2, 0.9)),
        const StageEffectStep(StageEffectKind.sparkle, target: RoleId('t')),
      ]),
      const BounceStep(RoleId('g')),
      SayStep(const Narrator(), 'n'),
    ]);
    expect(rolesOf(s), {
      const RoleId('p'),
      const RoleId('m'),
      const RoleId('t'),
      const RoleId('g')
    });
  });
}
