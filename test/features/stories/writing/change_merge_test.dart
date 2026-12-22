// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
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
