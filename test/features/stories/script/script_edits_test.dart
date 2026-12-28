// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'sample_script.dart';

void main() {
  bool valid(StoryScript script) => validateScript(script) is ValidScript;

  StoryScript edited(EditResult result) => switch (result) {
        Edited(:final script) => script,
        EditRefused() => fail('refused: $result'),
        Unchanged() => fail('unchanged'),
      };

  EditRefusal refused(EditResult result) => switch (result) {
        EditRefused(:final reason) => reason,
        Edited() => fail('was edited'),
        Unchanged() => fail('unchanged'),
      };

  void unchanged(EditResult result, StoryScript script) {
    expect(result, isA<Unchanged>());
    expect((result as Unchanged).script, same(script));
  }

  group('linesWithPaths', () {
    test('lists a scene\'s lines in play order, the travel\'s first', () {
      final script = sampleScript();
      final meadow = linesWithPaths(script.scenes[0]);
      expect([
        for (final l in meadow) l.path
      ], [
        LinePath('meadow', [0]),
        LinePath('meadow', [2]),
        LinePath('meadow', [3]),
        LinePath('meadow', [4, 2]),
      ]);
      final woods = linesWithPaths(script.scenes[2]);
      expect([
        for (final l in woods) l.path
      ], [
        LinePath('woods', [0], travel: true),
        LinePath('woods', [1]),
        LinePath('woods', [3]),
      ]);
      for (final l in [...meadow, ...woods]) {
        expect(identical(lineAt(script, l.path), l.line), isTrue);
      }
    });

    test('lineAt is null for paths that name no line', () {
      final script = sampleScript();
      for (final path in [
        LinePath('nowhere', [0]),
        LinePath('meadow', [1]), // an enter step
        LinePath('meadow', [4]), // the together step itself
        LinePath('meadow', [4, 0]), // a move inside it
        LinePath('meadow', [4, 9]),
        LinePath('meadow', [99]),
        LinePath('meadow', [-1]),
        LinePath('meadow', []),
        LinePath('meadow', [4, 2, 0]),
        LinePath('meadow', [0], travel: true), // no travel there
        LinePath('woods', [5], travel: true),
      ]) {
        expect(lineAt(script, path), isNull, reason: '$path');
      }
    });

    test('paths are values', () {
      expect(LinePath('a', [1, 2]), LinePath('a', [1, 2]));
      expect(LinePath('a', [1, 2]).hashCode, LinePath('a', [1, 2]).hashCode);
      expect(LinePath('a', [1]), isNot(LinePath('a', [1], travel: true)));
      expect(LinePath('a', [1]), isNot(LinePath('b', [1])));
      expect(LinePath('a', [1]), isNot(LinePath('a', [1, 0])));
    });
  });

  group('what this version doesn\'t know (ADR-0026)', () {
    final opaque =
        OpaqueStep(JsonExtras(const {'type': 'dance', 'role': 'fox'}));
    StoryScript withUnknown() {
      final script = sampleScript();
      final meadow = script.scenes[0];
      return StoryScript(
        cast: script.cast,
        mood: script.mood,
        style: script.style,
        extras: JsonExtras(const {'lighting': 'dim'}),
        scenes: [
          Scene(
            id: meadow.id,
            transition: meadow.transition,
            backdrop: meadow.backdrop,
            onStage: [
              for (final p in meadow.onStage)
                Placement(
                    role: p.role,
                    at: p.at,
                    facing: p.facing,
                    scale: p.scale,
                    figure: p.figure,
                    extras: JsonExtras(const {'glow': true})),
            ],
            timeline: [
              for (final step in meadow.timeline)
                if (step
                    case SayStep(:final speaker, :final text, :final recording))
                  SayStep(speaker, text,
                      recording: recording,
                      extras: JsonExtras(const {'emphasis': 'loud'}))
                else
                  step,
              opaque,
            ],
            extras: JsonExtras(const {'look': 'moonlit'}),
          ),
          ...script.scenes.skip(1),
        ],
      );
    }

    test('every edit keeps the extras and the opaque steps', () {
      final script = withUnknown();
      expect(valid(script), isTrue);
      expect(unknownStepsIn(script.scenes[0]), 1);
      final path = LinePath('meadow', [2]);
      final fox = script.cast.first;
      for (final after in [
        edited(setLineText(script, path, 'Hi!')),
        edited(attachRecording(script, path, const ClipRef('r-1'))),
        edited(moveStart(script, 'meadow', fox.id, const StagePoint(0.4, 0.8))),
        edited(scaleStart(script, 'meadow', fox.id, 1.2)),
        edited(swapRoleFigure(script, fox.id, const FigureRef('f-other'))),
        edited(swapBackdrop(script, 'meadow', Backdrop.paper)),
      ]) {
        expect(after.extras, script.extras);
        final meadow = after.scenes[0];
        expect(meadow.extras['look'], 'moonlit');
        expect(meadow.onStage.every((p) => p.extras['glow'] == true), isTrue);
        expect(meadow.timeline.last, opaque);
        expect(lineAt(after, path)!.extras['emphasis'], 'loud');
      }
    });

    test('extras compare by value', () {
      expect(
          JsonExtras(const {
            'a': [
              1,
              {'b': 2}
            ]
          }),
          JsonExtras(const {
            'a': [
              1,
              {'b': 2}
            ]
          }));
      expect(JsonExtras(const {'a': 1}), isNot(JsonExtras(const {'a': 2})));
      expect(JsonExtras(const {}), JsonExtras.empty);
      expect(OpaqueStep(JsonExtras(const {'type': 'x'})),
          OpaqueStep(JsonExtras(const {'type': 'x'})));
    });
  });

  group('setLineText', () {
    test(
        'changes only that line, in the timeline, a together step and a '
        'travel', () {
      final script = sampleScript();
      for (final path in [
        LinePath('meadow', [2]),
        LinePath('meadow', [4, 2]),
        LinePath('woods', [0], travel: true),
      ]) {
        final after = edited(setLineText(script, path, '  Hello there!  '));
        expect(lineAt(after, path)!.text, 'Hello there!');
        expect(lineAt(after, path)!.speaker, lineAt(script, path)!.speaker);
        expect(valid(after), isTrue);
        // Every other line is unchanged, the original too.
        for (final (i, scene) in after.scenes.indexed) {
          for (final l in linesWithPaths(scene)) {
            if (l.path == path) continue;
            expect(l.line.text, lineAt(script, l.path)!.text);
          }
          expect(scene.id, script.scenes[i].id);
          expect(scene.timeline.length, script.scenes[i].timeline.length);
        }
        expect(lineAt(script, path)!.text, isNot('Hello there!'));
      }
    });

    test('keeps the line\'s recording', () {
      final path = LinePath('meadow', [2]);
      final recorded =
          edited(attachRecording(sampleScript(), path, const ClipRef('r1')));
      final after = edited(setLineText(recorded, path, 'New words'));
      expect(lineAt(after, path)!.recording, const ClipRef('r1'));
    });

    test('keeps the travel\'s other fields and the scene\'s', () {
      final script = sampleScript();
      final after = edited(setLineText(
          script, LinePath('woods', [0], travel: true), 'Off we go'));
      final before = script.scenes[2], now = after.scenes[2];
      expect(now.transition, same(before.transition));
      expect(now.onStage, before.onStage);
      expect(now.travel!.screens, before.travel!.screens);
      expect(now.travel!.travellers, before.travel!.travellers);
      expect(now.travel!.duration, before.travel!.duration);
      expect(now.travel!.during[1], same(before.travel!.during[1]));
      expect(after.mood, script.mood);
      expect(after.style, script.style);
      expect(after.cast, script.cast);
    });

    test('refuses a blank text, a too long text and a path without a line', () {
      final script = sampleScript();
      final path = LinePath('meadow', [0]);
      expect(refused(setLineText(script, path, '   ')), EditRefusal.emptyText);
      expect(
          refused(setLineText(
              script, path, 'a' * (ScriptLimits.maxLineLength + 1))),
          EditRefusal.textTooLong);
      expect(refused(setLineText(script, LinePath('meadow', [1]), 'Hi')),
          EditRefusal.noSuchLine);
    });

    test('refuses a text that makes the story too long', () {
      // 156 s now; 390 more words take 156 s at speed 1.0: over 200 s.
      final script = oneScene(timeline: [
        SayStep(const Narrator(), words(390)),
        SayStep(const Narrator(), 'Short.'),
      ]);
      final result = setLineText(script, LinePath('s', [1]), words(390));
      expect(refused(result), EditRefusal.breaksRule);
      expect((result as EditRefused).issues.map((i) => i.kind),
          [ScriptIssueKind.tooLong]);
    });

    test('a story already breaking a rule stays editable for other changes',
        () {
      // Too long already (stored under older limits): a shorter line is fine.
      final long = oneScene(timeline: [
        SayStep(const Narrator(), words(390)),
        SayStep(const Narrator(), words(390)),
        SayStep(const Narrator(), words(5)),
      ]);
      expect(valid(long), isFalse);
      final after =
          edited(setLineText(long, LinePath('s', [2]), 'Short again.'));
      expect(lineAt(after, LinePath('s', [2]))!.text, 'Short again.');
    });
  });

  group('recordings', () {
    test('attach and remove a recording', () {
      final script = sampleScript();
      final path = LinePath('meadow', [4, 2]);
      final recorded =
          edited(attachRecording(script, path, const ClipRef('r1')));
      expect(lineAt(recorded, path)!.recording, const ClipRef('r1'));
      expect(lineAt(recorded, path)!.text, lineAt(script, path)!.text);
      expect(valid(recorded), isTrue);
      final again =
          edited(attachRecording(recorded, path, const ClipRef('r2')));
      expect(lineAt(again, path)!.recording, const ClipRef('r2'));
      final spoken = edited(removeRecording(again, path));
      expect(lineAt(spoken, path)!.recording, isNull);
      expect(valid(spoken), isTrue);
    });

    test('refuses a missing line and removing a recording that isn\'t there',
        () {
      final script = sampleScript();
      expect(
          refused(attachRecording(
              script, LinePath('meadow', [1]), const ClipRef('r'))),
          EditRefusal.noSuchLine);
      expect(refused(removeRecording(script, LinePath('meadow', [0]))),
          EditRefusal.noRecording);
      expect(refused(removeRecording(script, LinePath('x', [0]))),
          EditRefusal.noSuchLine);
    });
  });

  group('scriptFromScene', () {
    test('starts at the scene; a pan becomes a cut under the opening', () {
      final script = sampleScript();
      final from1 = scriptFromScene(script, 1);
      expect([for (final s in from1.scenes) s.id], ['village', 'woods']);
      expect(from1.scenes.first.transition, isA<Cut>());
      expect(from1.scenes.first.look, script.scenes[1].look);
      expect(script.scenes[1].transition, isA<Pan>());
      expect(valid(from1), isTrue);
      final from2 = scriptFromScene(script, 2);
      expect(from2.scenes.single.transition, isA<Change>());
      expect(from2.scenes.single, same(script.scenes[2]));
      expect(scriptFromScene(script, 0).scenes, script.scenes);
      expect(() => scriptFromScene(script, 3), throwsRangeError);
    });
  });

  group('start places and sizes', () {
    test('moveStart moves only that role\'s start in that scene', () {
      final script = sampleScript();
      final after = edited(
          moveStart(script, 'village', hedgehog, const StagePoint(0.6, 0.7)));
      final village = after.scenes[1];
      final moved = village.onStage.singleWhere((p) => p.role == hedgehog);
      expect((moved.at.x, moved.at.y), (0.6, 0.7));
      expect(moved.facing, Facing.left);
      expect(moved.scale, 1.0);
      final fox0 = village.onStage.singleWhere((p) => p.role == fox);
      expect(fox0, same(script.scenes[1].onStage[0]));
      expect(after.scenes[0], same(script.scenes[0]));
      expect(after.scenes[2], same(script.scenes[2]));
      expect(village.timeline, script.scenes[1].timeline);
      expect(village.backdrop, same(script.scenes[1].backdrop));
      expect(village.transition, same(script.scenes[1].transition));
      expect(valid(after), isTrue);
      // The original is unchanged.
      expect(script.scenes[1].onStage[1].at, right);
      // The stage's edges are on it.
      edited(moveStart(script, 'meadow', fox, const StagePoint(0, 1)));
      edited(moveStart(script, 'meadow', fox, const StagePoint(1, 0)));
    });

    test('scaleStart sets the size within 0.1–3 and keeps the rest', () {
      final script = sampleScript();
      for (final scale in [ScriptLimits.minScale, 1.7, ScriptLimits.maxScale]) {
        final after = edited(scaleStart(script, 'meadow', fox, scale));
        final p = after.scenes[0].onStage.single;
        expect(p.scale, scale);
        expect(p.at, left);
        expect(valid(after), isTrue);
      }
    });

    test(
        'refuses a place off the stage, a size out of range, an unknown '
        'scene or role and a role that enters later', () {
      final script = sampleScript();
      for (final at in const [
        StagePoint(-0.01, 0.5),
        StagePoint(0.5, 1.01),
        StagePoint(double.nan, 0.5),
      ]) {
        expect(refused(moveStart(script, 'meadow', fox, at)),
            EditRefusal.offStage);
      }
      for (final scale in [0.09, 3.01, double.nan, double.infinity]) {
        expect(refused(scaleStart(script, 'meadow', fox, scale)),
            EditRefusal.scaleOutOfRange);
      }
      expect(refused(moveStart(script, 'nowhere', fox, middle)),
          EditRefusal.noSuchScene);
      expect(refused(moveStart(script, 'meadow', ghost, middle)),
          EditRefusal.noSuchRole);
      // The hedgehog enters the meadow later: no start place there.
      expect(refused(moveStart(script, 'meadow', hedgehog, middle)),
          EditRefusal.notPlaced);
      expect(refused(scaleStart(script, 'meadow', hedgehog, 2)),
          EditRefusal.notPlaced);
    });

    test('a story already breaking a rule stays movable', () {
      final long = oneScene(timeline: [
        SayStep(const Narrator(), words(390)),
        SayStep(const Narrator(), words(390)),
      ]);
      expect(valid(long), isFalse);
      final after = edited(moveStart(long, 's', fox, middle));
      expect(after.scenes.single.onStage.single.at, middle);
    });
  });

  group('swaps', () {
    test(
        'swapRoleFigure changes the cast figure, keeps name, voice and the '
        'scenes', () {
      final script = sampleScript();
      final after =
          edited(swapRoleFigure(script, hedgehog, const FigureRef('f-new')));
      final member = after.cast.singleWhere((c) => c.id == hedgehog);
      expect(member.figure, const FigureRef('f-new'));
      expect(member.name, 'Hedgehog');
      expect(member.voice, same(hedgehogMember.voice));
      expect(after.cast[0], same(script.cast[0]));
      expect(after.scenes, script.scenes);
      expect(valid(after), isTrue);
      expect(script.cast[1].figure, const FigureRef('f-hedgehog'));
    });

    test(
        'swapRoleFigure allows a figure another role plays; refuses an '
        'unknown role', () {
      final script = sampleScript();
      final after =
          edited(swapRoleFigure(script, owl, const FigureRef('f-fox')));
      expect(after.cast[2].figure, after.cast[0].figure);
      expect(valid(after), isTrue);
      expect(refused(swapRoleFigure(script, ghost, const FigureRef('x'))),
          EditRefusal.noSuchRole);
    });

    test(
        'swapSceneFigure sets the scene\'s figure; null or the cast figure '
        'plays the cast figure again', () {
      final script = sampleScript();
      final swapped = edited(
          swapSceneFigure(script, 'village', fox, const FigureRef('f-cub')));
      final p = swapped.scenes[1].onStage.singleWhere((p) => p.role == fox);
      expect(p.figure, const FigureRef('f-cub'));
      expect(p.at, left);
      expect(swapped.scenes[0].onStage.single.figure, isNull);
      expect(swapped.cast, script.cast);
      expect(valid(swapped), isTrue);
      final back = edited(swapSceneFigure(swapped, 'village', fox, null));
      expect(back.scenes[1].onStage[0].figure, isNull);
      final cast = edited(
          swapSceneFigure(swapped, 'village', fox, const FigureRef('f-fox')));
      expect(cast.scenes[1].onStage[0].figure, isNull);
    });

    test(
        'swapSceneFigure refuses an unknown scene or role and a role that '
        'enters later', () {
      final script = sampleScript();
      const f = FigureRef('f');
      expect(refused(swapSceneFigure(script, 'x', fox, f)),
          EditRefusal.noSuchScene);
      expect(refused(swapSceneFigure(script, 'meadow', ghost, f)),
          EditRefusal.noSuchRole);
      expect(refused(swapSceneFigure(script, 'meadow', owl, f)),
          EditRefusal.notPlaced);
    });

    test('swapBackdrop sets the scene\'s backdrop and keeps a travel\'s tile',
        () {
      final script = sampleScript();
      const screen = ScreenBackdrop(ScreenRef('set/screen'));
      final after = edited(swapBackdrop(script, 'woods', screen));
      expect(after.scenes[2].backdrop, same(screen));
      expect(after.scenes[2].travel, same(script.scenes[2].travel));
      expect(after.scenes[2].onStage, script.scenes[2].onStage);
      expect(after.scenes[0], same(script.scenes[0]));
      expect(valid(after), isTrue);
      final paper = edited(swapBackdrop(after, 'woods', Backdrop.paper));
      expect(paper.scenes[2].backdrop, isA<CanvasBackdrop>());
      expect(
          refused(swapBackdrop(script, 'x', screen)), EditRefusal.noSuchScene);
    });

    test('swapBackdrop refuses a canvas that breaks a rule', () {
      final crowded = CanvasBackdrop(items: [
        for (var i = 0; i <= ScriptLimits.maxBackdropItems; i++)
          const BackdropItem(figure: FigureRef('f-tree'), at: middle),
      ]);
      final result = swapBackdrop(sampleScript(), 'meadow', crowded);
      expect(refused(result), EditRefusal.breaksRule);
      expect((result as EditRefused).issues.map((i) => i.kind),
          [ScriptIssueKind.tooManyBackdropItems]);
    });
  });

  group('no-ops are Unchanged (review D5)', () {
    test('the same place, size, figure, screen, paper, text or recording', () {
      final script = sampleScript();
      unchanged(moveStart(script, 'meadow', fox, left), script);
      unchanged(
          moveStart(script, 'meadow', fox, const StagePoint(0.3, 0.9)), script);
      unchanged(scaleStart(script, 'meadow', fox, 1.0), script);
      unchanged(swapRoleFigure(script, fox, const FigureRef('f-fox')), script);
      unchanged(swapSceneFigure(script, 'meadow', fox, null), script);
      unchanged(
          swapSceneFigure(script, 'meadow', fox, const FigureRef('f-fox')),
          script);
      unchanged(
          swapBackdrop(
              script, 'meadow', const ImageBackdrop(DrawingRef('d-meadow'))),
          script);
      // The village's canvas, made again: equal by value.
      unchanged(
          swapBackdrop(
              script,
              'village',
              CanvasBackdrop(
                fill: const GradientFill(
                    topArgb: 0xFF87CEEB, bottomArgb: 0xFFFFFFFF),
                items: const [
                  BackdropItem(
                      figure: FigureRef('f-tree'),
                      at: StagePoint(0.2, 0.8),
                      scale: 1.5),
                  BackdropItem(
                      figure: FigureRef('f-house'),
                      at: StagePoint(0.8, 0.8),
                      facing: Facing.left),
                ],
              )),
          script);
      final line = LinePath('meadow', [0]);
      unchanged(setLineText(script, line, ' ${words(10)} '), script);
      final recorded =
          edited(attachRecording(script, line, const ClipRef('r-1')));
      unchanged(
          attachRecording(recorded, line, const ClipRef('r-1')), recorded);
    });

    test('paper with the same fill and the same screen are no change', () {
      final paper = oneScene(backdrop: CanvasBackdrop());
      unchanged(swapBackdrop(paper, 's', Backdrop.paper), paper);
      unchanged(
          swapBackdrop(
              paper, 's', CanvasBackdrop(fill: const SolidFill(0xFFFFF8E7))),
          paper);
      final screen = edited(
          swapBackdrop(paper, 's', const ScreenBackdrop(ScreenRef('s/a'))));
      unchanged(
          swapBackdrop(screen, 's', const ScreenBackdrop(ScreenRef('s/a'))),
          screen);
      // A different fill, another screen, scenery or unknown fields are a change.
      edited(
          swapBackdrop(paper, 's', CanvasBackdrop(fill: const SolidFill(1))));
      edited(swapBackdrop(paper, 's',
          CanvasBackdrop(fill: const GradientFill(topArgb: 1, bottomArgb: 2))));
      edited(swapBackdrop(screen, 's', const ScreenBackdrop(ScreenRef('s/b'))));
      edited(swapBackdrop(
          paper,
          's',
          CanvasBackdrop(items: const [
            BackdropItem(figure: FigureRef('f-tree'), at: middle)
          ])));
      edited(swapBackdrop(
          paper, 's', CanvasBackdrop(extras: JsonExtras({'glow': true}))));
    });

    test('the own backdrop chosen again without its unknown fields keeps them',
        () {
      final glow = JsonExtras(const {'glow': true});
      final screen = oneScene(
          backdrop: ScreenBackdrop(const ScreenRef('s/a'), extras: glow));
      unchanged(
          swapBackdrop(screen, 's', const ScreenBackdrop(ScreenRef('s/a'))),
          screen);
      final paper = oneScene(
          backdrop: CanvasBackdrop(
              fill: SolidFill(0xFFFFF8E7, extras: glow), extras: glow));
      unchanged(swapBackdrop(paper, 's', Backdrop.paper), paper);
      // Another screen, or a choice with its own unknown fields, is a change.
      edited(swapBackdrop(screen, 's', const ScreenBackdrop(ScreenRef('s/b'))));
      edited(swapBackdrop(
          screen,
          's',
          ScreenBackdrop(const ScreenRef('s/a'),
              extras: JsonExtras(const {'x': 1}))));
    });

    test('a refusal comes before Unchanged', () {
      final script = sampleScript();
      expect(refused(swapRoleFigure(script, ghost, const FigureRef('f-fox'))),
          EditRefusal.noSuchRole);
      expect(refused(moveStart(script, 'meadow', hedgehog, middle)),
          EditRefusal.notPlaced);
      expect(refused(swapBackdrop(script, 'x', Backdrop.paper)),
          EditRefusal.noSuchScene);
      expect(refused(setLineText(script, LinePath('meadow', [1]), 'x')),
          EditRefusal.noSuchLine);
    });

    test('a moved place keeps the unknown fields of the place it replaces', () {
      final kept = oneScene(onStage: [
        Placement(
            role: fox, at: StagePoint(0.3, 0.9, extras: JsonExtras({'z': 2}))),
      ]);
      unchanged(moveStart(kept, 's', fox, const StagePoint(0.3, 0.9)), kept);
      final moved = edited(moveStart(kept, 's', fox, middle));
      final at = moved.scenes.single.onStage.single.at;
      expect((at.x, at.y), (0.5, 0.9));
      expect(at.extras, JsonExtras({'z': 2}));
    });

    test('value equality of places, placements, backdrops and fills', () {
      expect(const StagePoint(0.1, 0.2), const StagePoint(0.1, 0.2));
      expect(const StagePoint(0.1, 0.2).hashCode,
          const StagePoint(0.1, 0.2).hashCode);
      expect(const StagePoint(0.1, 0.2), isNot(const StagePoint(0.2, 0.1)));
      const a = Placement(role: fox, at: left, figure: FigureRef('x'));
      expect(
          a,
          const Placement(
              role: fox, at: StagePoint(0.3, 0.9), figure: FigureRef('x')));
      expect(a, isNot(const Placement(role: fox, at: left)));
      expect(
          a,
          isNot(const Placement(
              role: fox, at: left, scale: 2, figure: FigureRef('x'))));
      expect(const SolidFill(1), const SolidFill(1));
      expect(const SolidFill(1), isNot(const SolidFill(2)));
      expect(const GradientFill(topArgb: 1, bottomArgb: 2),
          isNot(const SolidFill(1)));
      expect(const ImageBackdrop(DrawingRef('d')),
          const ImageBackdrop(DrawingRef('d')));
      expect(const ImageBackdrop(DrawingRef('d')),
          isNot(const ScreenBackdrop(ScreenRef('d'))));
      expect(CanvasBackdrop().hashCode, Backdrop.paper.hashCode);
    });
  });
}
