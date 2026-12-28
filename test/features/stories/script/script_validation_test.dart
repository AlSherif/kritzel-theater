// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'sample_script.dart';

typedef K = ScriptIssueKind;
typedef P = ScenePart;

const short = {K.tooShort};
const second = Duration(seconds: 1);

void main() {
  group('valid scripts', () {
    test('the sample is valid, without warnings, with its estimated length',
        () {
      final script = sampleScript();
      final result = validateScript(script);
      expect(result, isA<ValidScript>());
      final valid = result as ValidScript;
      expect(valid.script, same(script));
      expect(valid.warnings, isEmpty);
      expect(valid.estimatedLength, const Duration(milliseconds: 46800));
    });

    test('a too short script is valid with a tooShort warning', () {
      final result = validateScript(oneScene());
      expect(result, isA<ValidScript>());
      expect(issuesOf(oneScene()), [issue(K.tooShort)]);
    });

    test('a role speaking from offstage is valid with a warning', () {
      final script = oneScene(timeline: [
        SayStep(const RoleSpeaker(hedgehog), words(100)),
      ]);
      final result = validateScript(script);
      expect(result, isA<ValidScript>());
      expect((result as ValidScript).warnings.map((i) => i.kind),
          [K.speakerNotOnStage]);
      expect(issuesOf(script), [
        issue(K.speakerNotOnStage,
            scene: 0, part: P.timeline, index: 0, role: hedgehog),
      ]);
    });

    test('warnings and lists of a result cannot be modified', () {
      final valid = validateScript(oneScene()) as ValidScript;
      expect(() => valid.warnings.add(valid.warnings.first),
          throwsUnsupportedError);
      final invalid =
          validateScript(StoryScript(cast: const [], scenes: const []))
              as InvalidScript;
      expect(() => invalid.issues.clear(), throwsUnsupportedError);
    });
  });

  group('script-level issues', () {
    test('a script needs at least one scene', () {
      final result =
          validateScript(StoryScript(cast: const [], scenes: const []));
      expect(result, isA<InvalidScript>());
      expect(issuesOf(StoryScript(cast: const [], scenes: const [])),
          [issue(K.noScenes), issue(K.tooShort)]);
    });

    test('more than six scenes or six characters break the caps', () {
      // Seven scenes of 2 s curtain + 4 s line: 42 s, within the length limit.
      final script = StoryScript(
        cast: [
          for (var i = 0; i < 7; i++)
            CastMember(id: RoleId('r$i'), name: 'R$i', figure: FigureRef('f$i'))
        ],
        scenes: [
          for (var i = 0; i < 7; i++)
            Scene(id: 's$i', timeline: [SayStep(const Narrator(), words(10))])
        ],
      );
      expect(issuesOf(script),
          [issue(K.tooManyScenes), issue(K.tooManyCharacters)]);
    });

    test('six scenes are valid', () {
      final script = StoryScript(
        cast: const [foxMember],
        scenes: [
          for (var i = 0; i < 6; i++)
            Scene(id: 's$i', timeline: [SayStep(const Narrator(), words(10))])
        ],
      );
      expect(validateScript(script), isA<ValidScript>());
      expect(issuesOf(script), isEmpty);
    });

    test('an estimate above 200 s is too long; a full-length play fits', () {
      // 180 s: what a full-length play may take when staged.
      expect(
          validateScript(oneScene(timeline: [
            for (var i = 0; i < 18; i++) const WaitStep(Duration(seconds: 10)),
          ])),
          isA<ValidScript>());
      final script = oneScene(timeline: [
        for (var i = 0; i < 21; i++) const WaitStep(Duration(seconds: 10)),
      ]);
      expect(validateScript(script), isA<InvalidScript>());
      expect(issuesOf(script), [issue(K.tooLong)]);
    });

    test('cast issues come in kind order with cast index and role', () {
      final script = oneScene(
        cast: const [
          CastMember(id: RoleId(' '), name: 'Blank', figure: FigureRef('f')),
          CastMember(id: fox, name: 'Fox', figure: FigureRef('f')),
          CastMember(
              id: RoleId('fox '),
              name: '',
              figure: FigureRef('f'),
              voice: Voice(speed: 2.5)),
          CastMember(
              id: hedgehog,
              name: 'Hedgehog',
              figure: FigureRef('f'),
              voice: Voice(pitch: 0.4)),
        ],
      );
      expect(issuesOf(script, except: short), [
        issue(K.emptyRoleId, index: 0, role: const RoleId(' ')),
        issue(K.duplicateRoleId, index: 2, role: const RoleId('fox ')),
        issue(K.emptyRoleName, index: 2, role: const RoleId('fox ')),
        issue(K.voiceOutOfRange, index: 2, role: const RoleId('fox ')),
        issue(K.voiceOutOfRange, index: 3, role: hedgehog),
      ]);
    });

    test('voice limits are inclusive', () {
      final script = oneScene(cast: const [
        CastMember(
            id: fox,
            name: 'Fox',
            figure: FigureRef('f'),
            voice: Voice(pitch: 0.5, speed: 2.0)),
      ]);
      expect(issuesOf(script, except: short), isEmpty);
    });
  });

  group('scene-level issues', () {
    test('blank and duplicate scene ids, empty scenes', () {
      final script = StoryScript(cast: const [
        foxMember
      ], scenes: [
        Scene(id: '  ', timeline: const [WaitStep(second)]),
        Scene(id: 'a', timeline: const [WaitStep(second)]),
        Scene(id: ' a', timeline: const [WaitStep(second)]),
        Scene(id: 'b'),
      ]);
      expect(issuesOf(script, except: {K.tooManyScenes, ...short}), [
        issue(K.emptySceneId, scene: 0),
        issue(K.duplicateSceneId, scene: 2),
        issue(K.emptyScene, scene: 3),
      ]);
    });

    test('a scene with a travel and no timeline is not empty', () {
      final script = oneScene(
        timeline: const [],
        travel: Travel(tile: Backdrop.paper, screens: 1),
      );
      expect(issuesOf(script, except: short), isEmpty);
    });

    test('the first scene cannot be entered with a pan', () {
      final script = StoryScript(cast: const [
        foxMember
      ], scenes: [
        Scene(
            id: 'a',
            transition: const Pan(),
            timeline: const [WaitStep(second)]),
        Scene(
            id: 'b',
            transition: const Pan(),
            timeline: const [WaitStep(second)]),
      ]);
      expect(issuesOf(script, except: short), [
        issue(K.panWithoutPreviousScene, scene: 0, part: P.transition),
      ]);
    });

    test('transition durations must be within limits; a cut has none', () {
      Scene scene(String id, SceneTransition transition) => Scene(
          id: id, transition: transition, timeline: const [WaitStep(second)]);
      final script = StoryScript(cast: const [
        foxMember
      ], scenes: [
        scene('a', const Cut()),
        scene('b', const Pan(duration: Duration.zero)),
        scene('c', const Pan(duration: Duration(seconds: 11))),
        // A change lasts its pace, always within the limits.
        scene('d', const Change(pace: ChangePace.slow)),
      ]);
      expect(issuesOf(script, except: short), [
        issue(K.durationOutOfRange, scene: 1, part: P.transition),
        issue(K.durationOutOfRange, scene: 2, part: P.transition),
      ]);
    });
  });

  group('backdrops and travel', () {
    BackdropItem item({double x = 0.5, double scale = 1.0}) => BackdropItem(
        figure: const FigureRef('f'), at: StagePoint(x, 0.5), scale: scale);

    test('canvas items: count, position and scale, in backdrop and tile', () {
      final script = oneScene(
        backdrop: CanvasBackdrop(items: [for (var i = 0; i < 13; i++) item()]),
        travel: Travel(
          tile: CanvasBackdrop(items: [
            item(),
            item(x: -0.1, scale: 0.2),
            item(scale: 4.5),
          ]),
          screens: 1,
        ),
      );
      expect(issuesOf(script, except: short), [
        issue(K.tooManyBackdropItems, scene: 0, part: P.backdrop),
        issue(K.positionOutOfRange, scene: 0, part: P.travelTile, index: 1),
        issue(K.parameterOutOfRange, scene: 0, part: P.travelTile, index: 1),
        issue(K.parameterOutOfRange, scene: 0, part: P.travelTile, index: 2),
      ]);
    });

    test('twelve items and an image backdrop are fine', () {
      final script = oneScene(
        backdrop: CanvasBackdrop(items: [for (var i = 0; i < 12; i++) item()]),
        travel: Travel(tile: const ImageBackdrop(DrawingRef('d')), screens: 8),
      );
      expect(issuesOf(script, except: short), isEmpty);
    });

    test('travel screens and duration must be within limits', () {
      StoryScript withTravel(int screens, Duration? duration) => oneScene(
          travel: Travel(
              tile: Backdrop.paper, screens: screens, duration: duration));
      expect(
          issuesOf(withTravel(9, const Duration(seconds: 20)), except: short),
          [issue(K.parameterOutOfRange, scene: 0, part: P.travel)]);
      // Zero screens also give a zero default duration.
      expect(issuesOf(withTravel(0, null), except: short), [
        issue(K.parameterOutOfRange, scene: 0, part: P.travel),
        issue(K.durationOutOfRange, scene: 0, part: P.travel),
      ]);
      expect(
          issuesOf(withTravel(2, const Duration(seconds: 31)), except: short),
          [issue(K.durationOutOfRange, scene: 0, part: P.travel)]);
      expect(
          issuesOf(withTravel(2, const Duration(seconds: 30)), except: short),
          isEmpty);
    });
  });

  group('placements and steps', () {
    test('placements: unknown role, duplicate, position', () {
      final script = oneScene(onStage: const [
        Placement(role: fox, at: left),
        Placement(role: ghost, at: StagePoint(0.5, 1.2)),
        Placement(role: fox, at: right),
      ]);
      expect(issuesOf(script, except: short), [
        issue(K.unknownRole, scene: 0, part: P.onStage, index: 1, role: ghost),
        issue(K.positionOutOfRange, scene: 0, part: P.onStage, index: 1),
        issue(K.duplicatePlacement,
            scene: 0, part: P.onStage, index: 2, role: fox),
      ]);
    });

    test('stage-state errors for enter, exit, move and gestures', () {
      final script = oneScene(timeline: const [
        EnterStep(fox, middle),
        ExitStep(hedgehog),
        MoveStep(hedgehog, middle),
        BounceStep(hedgehog),
        WiggleStep(hedgehog),
        SpinStep(hedgehog),
        FlipStep(hedgehog),
        ScaleStep(hedgehog, 1.2),
      ]);
      final t = P.timeline;
      expect(issuesOf(script, except: short), [
        issue(K.roleAlreadyOnStage, scene: 0, part: t, index: 0, role: fox),
        for (var i = 1; i <= 7; i++)
          issue(K.roleNotOnStage, scene: 0, part: t, index: i, role: hedgehog),
      ]);
    });

    test('figure:float:away takes the role off stage, as an exit', () {
      final script = oneScene(timeline: [
        FigureEffectStep(fox, const EffectId('figure:float:away')),
        const EnterStep(fox, middle),
        const EnterStep(hedgehog, right),
        FigureEffectStep(hedgehog, const EffectId('figure:float:away')),
        const BounceStep(hedgehog),
      ]);
      expect(issuesOf(script, except: short), [
        issue(K.roleNotOnStage,
            scene: 0, part: P.timeline, index: 4, role: hedgehog),
      ]);
    });

    test('an unknown role reports only unknownRole', () {
      final script = oneScene(timeline: [
        const EnterStep(ghost, middle),
        const MoveStep(ghost, middle),
        SayStep(const RoleSpeaker(ghost), 'Boo'),
        const ExitStep(ghost),
        const EnterStep(ghost, middle),
      ]);
      expect(issuesOf(script, except: short), [
        for (var i = 0; i < 5; i++)
          issue(K.unknownRole,
              scene: 0, part: P.timeline, index: i, role: ghost),
      ]);
    });

    test('blank lines, positions, durations and parameters', () {
      final script = oneScene(timeline: [
        SayStep(const Narrator(), ' \n '),
        const EnterStep(hedgehog, StagePoint(1.01, 0.5)),
        const MoveStep(fox, StagePoint(0.5, double.nan)),
        const WaitStep(Duration.zero),
        const WaitStep(Duration(milliseconds: 10001)),
        const ScaleStep(fox, 3.1),
        const ScaleStep(fox, 0.09),
        const BounceStep(fox, times: 0),
        const BounceStep(fox, times: 6),
        const SpinStep(fox, turns: 4),
        const WiggleStep(fox, duration: Duration(seconds: -1)),
        const ExitStep(fox, duration: Duration(seconds: 10)),
      ]);
      final t = P.timeline;
      expect(issuesOf(script, except: short), [
        issue(K.emptyLine, scene: 0, part: t, index: 0),
        issue(K.positionOutOfRange, scene: 0, part: t, index: 1),
        issue(K.positionOutOfRange, scene: 0, part: t, index: 2),
        issue(K.durationOutOfRange, scene: 0, part: t, index: 3),
        issue(K.durationOutOfRange, scene: 0, part: t, index: 4),
        for (final i in [5, 6, 7, 8, 9])
          issue(K.parameterOutOfRange, scene: 0, part: t, index: i),
        issue(K.durationOutOfRange, scene: 0, part: t, index: 10),
      ]);
    });

    test('parameter limits are inclusive', () {
      final script = oneScene(timeline: const [
        ScaleStep(fox, 3.0),
        ScaleStep(fox, 0.1),
        BounceStep(fox, times: 1),
        BounceStep(fox, times: 5),
        SpinStep(fox, turns: 3),
      ]);
      expect(issuesOf(script, except: short), isEmpty);
    });
  });

  group('stage state', () {
    test('flows from the travel during steps into the timeline', () {
      final script = oneScene(
        onStage: const [],
        travel: Travel(
          tile: Backdrop.paper,
          screens: 1,
          during: const [EnterStep(fox, left), EnterStep(hedgehog, right)],
        ),
        timeline: const [
          ExitStep(hedgehog),
          WiggleStep(fox),
          EnterStep(fox, middle),
          MoveStep(hedgehog, middle),
        ],
      );
      expect(issuesOf(script, except: short), [
        issue(K.roleAlreadyOnStage,
            scene: 0, part: P.timeline, index: 2, role: fox),
        issue(K.roleNotOnStage,
            scene: 0, part: P.timeline, index: 3, role: hedgehog),
      ]);
    });

    test('is reset to the placements in each scene', () {
      final script = StoryScript(cast: const [
        foxMember,
        hedgehogMember
      ], scenes: [
        Scene(
            id: 'a',
            timeline: const [EnterStep(hedgehog, right), ExitStep(fox)]),
        Scene(
          id: 'b',
          onStage: const [Placement(role: fox, at: left)],
          timeline: const [WiggleStep(fox), WiggleStep(hedgehog)],
        ),
      ]);
      expect(issuesOf(script, except: short), [
        issue(K.roleNotOnStage,
            scene: 0, part: P.timeline, index: 1, role: fox),
        issue(K.roleNotOnStage,
            scene: 1, part: P.timeline, index: 1, role: hedgehog),
      ]);
    });

    test(
        'together children see the state before the group; effects apply after',
        () {
      final script = oneScene(timeline: [
        // Valid against the state before: fox on stage, hedgehog off.
        TogetherStep(const [ExitStep(fox), EnterStep(hedgehog, right)]),
        // After the group: hedgehog on stage, fox off.
        TogetherStep(const [MoveStep(hedgehog, middle), EnterStep(fox, left)]),
        TogetherStep(const [EnterStep(owl, middle), WaitStep(second)]),
        TogetherStep(const [ExitStep(hedgehog), WiggleStep(hedgehog)]),
      ], cast: const [
        foxMember,
        hedgehogMember,
        owlMember
      ]);
      expect(issuesOf(script, except: short), [
        issue(K.togetherRoleConflict,
            scene: 0, part: P.timeline, index: 3, child: 1, role: hedgehog),
      ]);

      // The wiggle is checked against the state before the group, not after the enter.
      final enterAndWiggle = oneScene(timeline: [
        TogetherStep(const [EnterStep(hedgehog, right), WiggleStep(hedgehog)]),
      ]);
      expect(issuesOf(enterAndWiggle, except: short), [
        issue(K.roleNotOnStage,
            scene: 0, part: P.timeline, index: 0, child: 1, role: hedgehog),
        issue(K.togetherRoleConflict,
            scene: 0, part: P.timeline, index: 0, child: 1, role: hedgehog),
      ]);
    });
  });

  group('together groups', () {
    test('size, nesting, lines and role conflicts', () {
      final script = oneScene(
        onStage: const [
          Placement(role: fox, at: left),
          Placement(role: hedgehog, at: right),
        ],
        timeline: [
          TogetherStep(const [WiggleStep(fox)]),
          TogetherStep([
            const WiggleStep(fox),
            TogetherStep(const [WaitStep(second), WaitStep(second)]),
          ]),
          TogetherStep([
            SayStep(const Narrator(), 'One'),
            SayStep(const RoleSpeaker(hedgehog), 'Two'),
          ]),
          TogetherStep([
            SayStep(const RoleSpeaker(fox), 'Hi'),
            const BounceStep(fox),
            const MoveStep(ghost, middle),
          ]),
        ],
      );
      final t = P.timeline;
      expect(issuesOf(script, except: short), [
        issue(K.togetherTooSmall, scene: 0, part: t, index: 0),
        issue(K.nestedTogether, scene: 0, part: t, index: 1, child: 1),
        issue(K.togetherMultipleLines, scene: 0, part: t, index: 2),
        issue(K.togetherRoleConflict,
            scene: 0, part: t, index: 3, child: 1, role: fox),
        issue(K.unknownRole,
            scene: 0, part: t, index: 3, child: 2, role: ghost),
      ]);
    });

    test('children in the travel are located in the travel part', () {
      final script = oneScene(
        travel: Travel(tile: Backdrop.paper, screens: 1, travellers: const [
          fox
        ], during: [
          const WaitStep(second),
          TogetherStep(const [WiggleStep(fox), WiggleStep(hedgehog)]),
        ]),
      );
      expect(issuesOf(script, except: short), [
        issue(K.roleNotOnStage,
            scene: 0, part: P.travel, index: 1, child: 1, role: hedgehog),
      ]);
    });
  });

  test('issues come in a deterministic order', () {
    final script = StoryScript(
      cast: const [
        foxMember,
        CastMember(id: fox, name: 'Fox 2', figure: FigureRef('f')),
      ],
      scenes: [
        Scene(
          id: '',
          transition: const Pan(),
          onStage: const [Placement(role: ghost, at: StagePoint(2, 0.5))],
          timeline: [SayStep(const Narrator(), '')],
        ),
        Scene(
          id: 's',
          transition: const Pan(duration: Duration.zero),
          backdrop: CanvasBackdrop(items: const [
            BackdropItem(figure: FigureRef('f'), at: middle, scale: 9),
          ]),
          timeline: const [MoveStep(fox, middle)],
        ),
      ],
    );
    expect(issuesOf(script), [
      issue(K.tooShort),
      issue(K.duplicateRoleId, index: 1, role: fox),
      issue(K.emptySceneId, scene: 0),
      issue(K.panWithoutPreviousScene, scene: 0, part: P.transition),
      issue(K.unknownRole, scene: 0, part: P.onStage, index: 0, role: ghost),
      issue(K.positionOutOfRange, scene: 0, part: P.onStage, index: 0),
      issue(K.emptyLine, scene: 0, part: P.timeline, index: 0),
      issue(K.durationOutOfRange, scene: 1, part: P.transition),
      issue(K.parameterOutOfRange, scene: 1, part: P.backdrop, index: 0),
      issue(K.roleNotOnStage, scene: 1, part: P.timeline, index: 0, role: fox),
    ]);
  });

  test(
      'every issue kind is blocking except tooShort, speakerNotOnStage and '
      'lightTargetNotOnStage', () {
    expect(
      [
        for (final kind in K.values)
          if (!kind.blocking) kind
      ],
      [K.tooShort, K.speakerNotOnStage, K.lightTargetNotOnStage],
    );
  });

  group('immutability', () {
    test('changing the caller\'s lists does not change the script', () {
      final cast = [foxMember];
      final placements = [const Placement(role: fox, at: left)];
      final timeline = <TimelineStep>[const WaitStep(second)];
      final children = <TimelineStep>[
        const WaitStep(second),
        const WiggleStep(fox)
      ];
      final items = [const BackdropItem(figure: FigureRef('f'), at: middle)];
      final during = <TimelineStep>[const WaitStep(second)];
      final together = TogetherStep(children);
      final canvas = CanvasBackdrop(items: items);
      final travel = Travel(tile: Backdrop.paper, screens: 1, during: during);
      final scene = Scene(
          id: 's',
          backdrop: canvas,
          onStage: placements,
          travel: travel,
          timeline: timeline);
      final scenes = [scene];
      final script = StoryScript(cast: cast, scenes: scenes);

      cast.add(hedgehogMember);
      scenes.add(scene);
      placements.clear();
      timeline.add(together);
      children.clear();
      items.clear();
      during.clear();

      expect(script.cast, hasLength(1));
      expect(script.scenes, hasLength(1));
      expect(scene.onStage, hasLength(1));
      expect(scene.timeline, hasLength(1));
      expect(together.steps, hasLength(2));
      expect(canvas.items, hasLength(1));
      expect(travel.during, hasLength(1));
    });

    test('the script\'s lists throw on modification', () {
      final script = sampleScript();
      final scene = script.scenes[1];
      final canvas = scene.backdrop as CanvasBackdrop;
      final together = script.scenes[0].timeline.last as TogetherStep;
      final travel = script.scenes[2].travel!;
      expect(() => script.cast.add(foxMember), throwsUnsupportedError);
      expect(() => script.scenes.removeLast(), throwsUnsupportedError);
      expect(() => scene.onStage.clear(), throwsUnsupportedError);
      expect(() => scene.timeline.add(const WaitStep(second)),
          throwsUnsupportedError);
      expect(() => canvas.items.clear(), throwsUnsupportedError);
      expect(() => together.steps.clear(), throwsUnsupportedError);
      expect(() => travel.during.clear(), throwsUnsupportedError);
      expect(() => Backdrop.paper.items.clear(), throwsUnsupportedError);
    });
  });

  group('further rules', () {
    BackdropItem item({double x = 0.5}) =>
        BackdropItem(figure: const FigureRef('f'), at: StagePoint(x, 0.5));

    test('canvas rules apply to the travel tile and the backdrop alike', () {
      final script = oneScene(
        backdrop: CanvasBackdrop(items: [item(), item(x: 1.5)]),
        travel: Travel(
          tile: CanvasBackdrop(items: [for (var i = 0; i < 13; i++) item()]),
          screens: 1,
        ),
      );
      expect(issuesOf(script, except: short), [
        issue(K.positionOutOfRange, scene: 0, part: P.backdrop, index: 1),
        issue(K.tooManyBackdropItems, scene: 0, part: P.travelTile),
      ]);
    });

    test('blank role ids are not reported as duplicates of each other', () {
      final script = oneScene(
        cast: const [
          CastMember(id: RoleId(''), name: 'A', figure: FigureRef('f')),
          CastMember(id: RoleId(' '), name: 'B', figure: FigureRef('f')),
        ],
        onStage: const [],
      );
      expect(issuesOf(script, except: short), [
        issue(K.emptyRoleId, index: 0, role: const RoleId('')),
        issue(K.emptyRoleId, index: 1, role: const RoleId(' ')),
      ]);
    });

    test('a nested group reports only nestedTogether, not its contents', () {
      final script = oneScene(timeline: [
        TogetherStep([
          const WiggleStep(fox),
          TogetherStep(
              const [MoveStep(ghost, middle), WaitStep(Duration.zero)]),
        ]),
      ]);
      expect(issuesOf(script, except: short), [
        issue(K.nestedTogether, scene: 0, part: P.timeline, index: 0, child: 1),
      ]);
    });

    test('durations of together children are checked', () {
      final script = oneScene(timeline: [
        TogetherStep(const [
          WaitStep(Duration.zero),
          WiggleStep(fox, duration: Duration(seconds: 11)),
        ]),
      ]);
      expect(issuesOf(script, except: short), [
        issue(K.durationOutOfRange,
            scene: 0, part: P.timeline, index: 0, child: 0),
        issue(K.durationOutOfRange,
            scene: 0, part: P.timeline, index: 0, child: 1),
      ]);
    });

    test('an invalid script lists its warnings with the blocking issues', () {
      final script = oneScene(timeline: [
        const MoveStep(hedgehog, middle),
        SayStep(const RoleSpeaker(hedgehog), 'Hello'),
      ]);
      final result = validateScript(script);
      expect(result, isA<InvalidScript>());
      expect((result as InvalidScript).issues.map((i) => i.kind),
          [K.tooShort, K.roleNotOnStage, K.speakerNotOnStage]);
    });

    test(
        'defaults: paper backdrop, a night fade, plain look, empty scene lists, '
        'standard voice', () {
      final scene = Scene(id: 's');
      expect(scene.backdrop, same(Backdrop.paper));
      expect(scene.transition, Change.between);
      expect(scene.transition.duration, ChangePace.normal.duration);
      expect(scene.look, SceneLook.plain);
      expect(scene.onStage, isEmpty);
      expect(scene.timeline, isEmpty);
      expect(scene.travel, isNull);
      expect(Backdrop.paper.items, isEmpty);
      expect(Backdrop.paper.fill, same(Fill.paper));
      expect(Fill.paper.argb, 0xFFFFF8E7);
      expect(foxMember.voice, same(Voice.standard));
      expect(Voice.standard.pitch, 1.0);
      expect(Voice.standard.speed, 1.0);
    });
  });

  group('format v2 (ADR-0022)', () {
    test('placement scale 0.1..3; figure and look as drawn are free', () {
      final script = oneScene(onStage: const [
        Placement(role: fox, at: left, scale: 3, facing: Facing.asDrawn),
        Placement(
            role: hedgehog,
            at: right,
            scale: 0.1,
            figure: FigureRef('f-small')),
      ]);
      expect(issuesOf(script, except: short), isEmpty);
      final wrong = oneScene(onStage: const [
        Placement(role: fox, at: left, scale: 3.01),
        Placement(role: hedgehog, at: right, scale: 0.09),
      ]);
      expect(issuesOf(wrong, except: short), [
        for (final i in [0, 1])
          issue(K.parameterOutOfRange, scene: 0, part: P.onStage, index: i),
      ]);
    });

    test('only the travellers are on stage during a travel', () {
      final script = oneScene(
        onStage: const [
          Placement(role: fox, at: left),
          Placement(role: hedgehog, at: right),
        ],
        travel: Travel(
          tile: Backdrop.paper,
          screens: 1,
          travellers: const [fox],
          during: const [
            BounceStep(fox),
            WiggleStep(hedgehog),
            EnterStep(hedgehog, middle),
          ],
        ),
        timeline: const [WiggleStep(hedgehog), WiggleStep(fox)],
      );
      expect(issuesOf(script, except: short), [
        issue(K.roleNotOnStage,
            scene: 0, part: P.travel, index: 1, role: hedgehog),
        // It arrives with the backdrop although it entered during the travel.
        issue(K.roleAlreadyOnStage, scene: 0, part: P.travel, role: hedgehog),
      ]);
    });

    test('travellers must be placed, once, and in the cast', () {
      final script = oneScene(
        travel: Travel(
            tile: Backdrop.paper,
            screens: 1,
            travellers: const [fox, fox, hedgehog, ghost]),
      );
      expect(issuesOf(script, except: short), [
        issue(K.travellerNotOnStage, scene: 0, part: P.travel, role: fox),
        issue(K.travellerNotOnStage, scene: 0, part: P.travel, role: hedgehog),
        issue(K.unknownRole, scene: 0, part: P.travel, role: ghost),
      ]);
    });

    test('stage effects: ranges, any effect around a figure on stage', () {
      final t = P.timeline;
      final script = oneScene(timeline: const [
        StageEffectStep(EffectIds.magicSparkle,
            target: fox,
            strength: 1,
            colour: 0xFFFFFFFF,
            at: StagePoint(0, 1),
            duration: Duration(seconds: 10)),
        StageEffectStep(EffectIds.weatherRain,
            strength: 0, direction: 82, duration: Duration(seconds: 60)),
        StageEffectEnd(effect: EffectIds.weatherRain),
        StageEffectEnd(),
      ]);
      expect(issuesOf(script, except: short), isEmpty);
      final wrong = oneScene(timeline: const [
        StageEffectStep(EffectIds.dayToNight, target: fox),
        StageEffectStep(EffectIds.magicSparkle, target: hedgehog),
        StageEffectStep(EffectIds.magicSparkle, target: ghost),
        StageEffectStep(EffectIds.weatherSnow, strength: 1.01),
        StageEffectStep(EffectIds.weatherWind, direction: double.infinity),
        StageEffectStep(EffectIds.nightToDay, colour: 0x100000000),
        StageEffectStep(EffectIds.lightWarm, at: StagePoint(1.5, 0)),
        StageEffectStep(EffectIds.magicSparkle,
            duration: Duration(milliseconds: 10001)),
        StageEffectStep(EffectIds.weatherClouds,
            duration: Duration(milliseconds: 60001)),
        StageEffectEnd(effect: EffectIds.magicSparkle),
      ]);
      expect(issuesOf(wrong, except: short), [
        issue(K.roleNotOnStage, scene: 0, part: t, index: 1, role: hedgehog),
        issue(K.unknownRole, scene: 0, part: t, index: 2, role: ghost),
        for (final i in [3, 4, 5])
          issue(K.parameterOutOfRange, scene: 0, part: t, index: i),
        issue(K.positionOutOfRange, scene: 0, part: t, index: 6),
        issue(K.durationOutOfRange, scene: 0, part: t, index: 7),
        issue(K.durationOutOfRange, scene: 0, part: t, index: 8),
        issue(K.parameterOutOfRange, scene: 0, part: t, index: 9),
      ]);
    });

    test('a shadow effect may name a cast role off stage (plan shadows)', () {
      final t = P.timeline;
      final script = oneScene(timeline: const [
        StageEffectStep(EffectId('shadow:looming'), target: hedgehog),
        StageEffectStep(EffectId('shadow:area'), target: hedgehog),
        StageEffectStep(EffectId('shadow:passing:bird'), target: hedgehog),
      ]);
      expect(issuesOf(script, except: short), isEmpty);
      final wrong = oneScene(timeline: const [
        StageEffectStep(EffectId('shadow:looming'), target: ghost),
        StageEffectStep(EffectId('light:warm'), target: hedgehog),
        StageEffectStep(EffectId('weather:rain'), target: hedgehog),
      ]);
      expect(issuesOf(wrong, except: short), [
        issue(K.unknownRole, scene: 0, part: t, index: 0, role: ghost),
        issue(K.roleNotOnStage, scene: 0, part: t, index: 1, role: hedgehog),
        issue(K.roleNotOnStage, scene: 0, part: t, index: 2, role: hedgehog),
      ]);
      expect(
          StageEffectStep.mayTargetOffStage(const EffectId('shadow')), isTrue);
      expect(StageEffectStep.mayTargetOffStage(const EffectId('magic:sparkle')),
          isFalse);
    });

    test('figure effects and transformations act on roles on stage', () {
      final t = P.timeline;
      final script = oneScene(timeline: [
        FigureEffectStep(fox, EffectIds.figureFallOver,
            strength: 1, direction: StageSide.left),
        FigureEffectStep(fox, EffectIds.figureRest, strength: 0),
        const TransformStep(fox, FigureRef('f-frog'), look: TransformLook.spin),
        TogetherStep(const [
          FigureEffectStep(fox, EffectIds.figureHop),
          StageEffectStep(EffectIds.magicSparkle, target: fox),
        ]),
      ]);
      expect(issuesOf(script, except: short), isEmpty);
      final wrong = oneScene(timeline: [
        FigureEffectStep(hedgehog, EffectIds.figureBow),
        FigureEffectStep(fox, EffectIds.figureBow, strength: 1.5),
        const TransformStep(ghost, FigureRef('f')),
        const TransformStep(fox, FigureRef('f'), duration: Duration.zero),
        TogetherStep(const [
          FigureEffectStep(fox, EffectIds.figureHop),
          TransformStep(fox, FigureRef('f')),
        ]),
      ]);
      expect(issuesOf(wrong, except: short), [
        issue(K.roleNotOnStage, scene: 0, part: t, index: 0, role: hedgehog),
        issue(K.parameterOutOfRange, scene: 0, part: t, index: 1),
        issue(K.unknownRole, scene: 0, part: t, index: 2, role: ghost),
        issue(K.durationOutOfRange, scene: 0, part: t, index: 3),
        issue(K.togetherRoleConflict,
            scene: 0, part: t, index: 4, child: 1, role: fox),
      ]);
      expect(FigureEffectStep(fox, EffectIds.figureSquash).duration,
          const Duration(milliseconds: 1500));
      // A deeper id takes its parent's length, an unknown one the fade.
      expect(FigureEffectStep(fox, const EffectId('figure:hop:high')).duration,
          const Duration(milliseconds: 750));
      expect(FigureEffectStep(fox, const EffectId('figure:twirl')).duration,
          TimingDefaults.effectFade);
      expect(
          FigureEffectStep(fox, EffectIds.figureBow,
                  duration: const Duration(seconds: 2))
              .duration,
          const Duration(seconds: 2));
    });

    test('effect ids and settings need their form (format v6)', () {
      final t = P.timeline;
      final good = oneScene(timeline: [
        const StageEffectStep(EffectId('light')),
        const StageEffectStep(EffectId('weather:storm:rain:heavy:far')),
        StageEffectStep(const EffectId('light:lamp'),
            source: const LightSourceTarget(LookId('lamp')),
            settings: EffectSettings(const {'tint': 'warm', 'size': 0.4})),
        const StageEffectStep(EffectIds.light, source: AmbientSource.sky),
        FigureEffectStep(fox, const EffectId('figure:float'),
            settings: EffectSettings(const {'height': 0.3})),
        const StageEffectEnd(category: 'weather'),
        const StageEffectEnd(effect: EffectId('light:lamp')),
      ]);
      expect(issuesOf(good, except: short), isEmpty);
      final wrong = oneScene(timeline: [
        const StageEffectStep(EffectId('Weather:Rain')),
        const StageEffectStep(EffectId('a:b:c:d:e:f')),
        StageEffectStep(EffectIds.light,
            settings: EffectSettings({
              for (var i = 0; i < 13; i++) 'n$i': 1,
            })),
        StageEffectStep(EffectIds.light,
            settings: EffectSettings(const {'size': double.nan})),
        FigureEffectStep(fox, EffectIds.figureHop,
            settings: EffectSettings(const {'Bad Name': 'x'})),
        const StageEffectEnd(category: 'weather:rain'),
        const StageEffectEnd(effect: EffectId('weather:thunder')),
        const StageEffectStep(EffectIds.light,
            source: AmbientSource(LookId('Not An Id'))),
      ]);
      expect(issuesOf(wrong, except: short), [
        for (final i in [0, 1, 2, 3, 4, 5])
          issue(K.malformedEffectId, scene: 0, part: t, index: i),
        issue(K.parameterOutOfRange, scene: 0, part: t, index: 6),
        issue(K.malformedLookId, scene: 0, part: t, index: 7),
      ]);
    });

    test('bursts take their own length; lasting effects the fade', () {
      expect(const StageEffectStep(EffectIds.magicSparkle).stepDuration,
          TimingDefaults.sparkle);
      expect(const StageEffectStep(EffectId('magic:sparkle:gold')).stepDuration,
          TimingDefaults.sparkle);
      expect(const StageEffectStep(EffectIds.weatherThunder).stepDuration,
          TimingDefaults.thunder);
      expect(
          const StageEffectStep(EffectIds.magicSparkle,
                  duration: Duration(seconds: 4))
              .stepDuration,
          const Duration(seconds: 4));
      expect(
          const StageEffectStep(EffectIds.weatherRain,
                  duration: Duration(seconds: 30))
              .stepDuration,
          TimingDefaults.effectFade);
      expect(const StageEffectStep(EffectId('shadow:area')).isBurst, isFalse);
      expect(const StageEffectStep(EffectIds.shadowPassing).stepDuration,
          const Duration(milliseconds: 2500));
      expect(const StageEffectStep(EffectId('shadow:passing:bird')).isBurst,
          isTrue);
      expect(
          const StageEffectStep(EffectId('shadow:looming')).isBurst, isFalse);
    });

    test('a peek needs the role off stage and leaves it there; arcs in range',
        () {
      final t = P.timeline;
      final script = oneScene(onStage: const [], timeline: const [
        EnterStep(fox, StagePoint(0.2, 0.8), peek: true),
        // Still off stage after the peek: it can enter.
        EnterStep(fox, StagePoint(0.3, 0.8)),
        MoveStep(fox, StagePoint(0.7, 0.8), arc: 0.5, roll: true),
      ]);
      expect(issuesOf(script, except: short), isEmpty);
      final wrong = oneScene(timeline: const [
        EnterStep(fox, StagePoint(0.2, 0.8), peek: true),
        MoveStep(fox, StagePoint(0.7, 0.8), arc: 0.6),
        MoveStep(fox, StagePoint(0.7, 0.8), arc: -0.1),
      ]);
      expect(issuesOf(wrong, except: short), [
        issue(K.peekOnStage, scene: 0, part: t, index: 0, role: fox),
        issue(K.parameterOutOfRange, scene: 0, part: t, index: 1),
        issue(K.parameterOutOfRange, scene: 0, part: t, index: 2),
      ]);
    });

    test('stored text limits count code points', () {
      final emoji = '\u{1F98A}'; // two UTF-16 units, one code point
      final name = List.filled(ScriptLimits.maxNameLength, emoji).join();
      final script = StoryScript(
        cast: [CastMember(id: fox, name: name, figure: const FigureRef('f'))],
        scenes: [
          Scene(
            id: 's',
            stageWish: 'x' * ScriptLimits.maxStageWishLength,
            onStage: const [Placement(role: fox, at: left)],
            timeline: [
              SayStep(const Narrator(), 'x' * ScriptLimits.maxLineLength),
            ],
          ),
        ],
      );
      expect(issuesOf(script, except: {K.tooLong, ...short}), isEmpty);
      final long = StoryScript(
        cast: [
          CastMember(id: fox, name: '$name$emoji', figure: const FigureRef('f'))
        ],
        scenes: [
          Scene(
            id: 's',
            stageWish: 'x' * (ScriptLimits.maxStageWishLength + 1),
            timeline: [
              SayStep(const Narrator(), 'x' * (ScriptLimits.maxLineLength + 1)),
            ],
          ),
        ],
      );
      expect(issuesOf(long, except: {K.tooLong, ...short}), [
        issue(K.textTooLong, index: 0, role: fox),
        issue(K.textTooLong, scene: 0),
        issue(K.textTooLong, scene: 0, part: P.timeline, index: 0),
      ]);
    });

    test('a screen backdrop needs no checks; defaults of v2', () {
      final script = oneScene(backdrop: const ScreenBackdrop(ScreenRef('s/1')));
      expect(issuesOf(script, except: short), isEmpty);
      final plain = StoryScript(cast: const [], scenes: const []);
      expect(plain.mood, StoryMood.cheerful);
      expect(plain.style, StoryStyle.paper);
      expect(const Placement(role: fox, at: left).scale, 1.0);
      expect(const Placement(role: fox, at: left).figure, isNull);
      expect(Scene(id: 's').stageWish, isNull);
      expect(const Pan().toward, StageDirection.right);
      expect(Travel(tile: Backdrop.paper, screens: 1).travellers, isEmpty);
      expect(StageEffectStep(EffectIds.weatherRain).stepDuration,
          TimingDefaults.effectFade);
      expect(ScriptLimits.maxCharacters, 6);
    });
  });

  group('format v3 (ADR-0022, amendment v3)', () {
    test('a role enters at a size 0.1..3, inclusive', () {
      final script = oneScene(timeline: const [
        EnterStep(hedgehog, right, scale: 0.1),
        ExitStep(hedgehog),
        EnterStep(hedgehog, right, scale: 3),
      ]);
      expect(issuesOf(script, except: short), isEmpty);
      final wrong = oneScene(timeline: const [
        EnterStep(hedgehog, right, scale: 0.09),
        ExitStep(hedgehog),
        EnterStep(hedgehog, right, scale: 3.01),
        ExitStep(hedgehog),
        EnterStep(hedgehog, right, scale: double.nan),
      ]);
      expect(issuesOf(wrong, except: short), [
        for (final i in [0, 2, 4])
          issue(K.parameterOutOfRange, scene: 0, part: P.timeline, index: i),
      ]);
    });

    test('a role enters and exits in every direction', () {
      final script = oneScene(timeline: [
        for (final from in StageDirection.values) ...[
          EnterStep(hedgehog, right, from: from),
          for (final toward in StageDirection.values) ...[
            ExitStep(hedgehog, toward: toward),
            EnterStep(hedgehog, right, from: from),
          ],
          const ExitStep(hedgehog),
        ],
      ]);
      expect(issuesOf(script, except: short), isEmpty);
    });

    test('defaults: from the left, at base size, toward the right', () {
      const enter = EnterStep(hedgehog, right);
      expect(enter.from, StageDirection.left);
      expect(enter.scale, 1.0);
      expect(const ExitStep(hedgehog).toward, StageDirection.right);
    });
  });
}
