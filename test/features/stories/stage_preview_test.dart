// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/domain/stage_preview.dart';
import 'package:kritzel_theater/features/stories/presentation/library_theater_images.dart';
import 'package:kritzel_theater/features/stories/presentation/preview_backdrops.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

final ShowTexts texts = (
  opening: 'Welcome!',
  hello: (name) => 'Hi, I am $name!',
  helloUnnamed: 'Hi!',
  ending: 'The end.',
  unnamed: 'Figure',
);

ValidScript valid(StoryScript script) => switch (validateScript(script)) {
      ValidScript v => v,
      InvalidScript(:final issues) => fail('invalid: $issues'),
    };

List<TimelineStep> flat(List<TimelineStep> steps) => [
      for (final step in steps)
        if (step is TogetherStep) ...step.steps else step
    ];

Figure libFigure(String id,
        {SuggestedRole role = SuggestedRole.actor,
        String? name,
        bool? speaks,
        FigureFacing facing = FigureFacing.right,
        String drawing = 'd1'}) =>
    Figure(
      id: FigureId(id),
      drawing: DrawingId(drawing),
      role: role,
      name: name,
      speaks: speaks,
      facing: facing,
      box: PixelBox(x: 100, y: 100, width: 100, height: 200),
      createdAt: DateTime.utc(2026),
    );

void main() {
  group('buildPreviewScript', () {
    final backdrops = <String, Backdrop>{
      'paper': Backdrop.paper,
      'drawing': const ImageBackdrop(DrawingRef('d1')),
      'layout': layoutBackdrop(
        SceneryLayout(
          id: const LayoutId('l'),
          fill: const GradientLayoutFill(topArgb: 1, bottomArgb: 2),
          items: [
            for (var i = 0; i < 14; i++)
              LayoutItem(
                  figure: FigureId('tree$i'),
                  x: i / 14,
                  y: 0.8,
                  scale: 0.1,
                  facing: FigureFacing.left),
          ],
          createdAt: DateTime.utc(2026),
        ),
        {
          for (var i = 0; i < 14; i++)
            FigureId('tree$i'): libFigure('tree$i', role: SuggestedRole.scenery)
        },
      ),
    };

    for (final MapEntry(key: role, value: backdrop) in backdrops.entries) {
      for (var count = 1; count <= 4; count++) {
        test('$count figures on a $role backdrop make a valid script', () {
          final figures = [
            for (var i = 0; i < count; i++)
              ShowFigure(
                figure: FigureRef('f$i'),
                name: i.isEven ? 'Name$i' : null,
                speaks: i < 2,
              ),
          ];
          final script = valid(buildPreviewScript(
              backdrop: backdrop, figures: figures, texts: texts));
          final scene = script.script.scenes.single;
          expect(scene.backdrop, same(backdrop));
          final steps = flat(scene.timeline);
          expect(steps.whereType<EnterStep>(), hasLength(count));
          final lines = [for (final s in steps.whereType<SayStep>()) s.text];
          expect(lines.first, 'Welcome!');
          expect(lines.last, 'The end.');
          if (count >= 1) expect(lines, contains('Hi, I am Name0!'));
          if (count >= 2) expect(lines, contains('Hi!'));
          expect(steps.whereType<WiggleStep>(),
              hasLength(count - 2 < 0 ? 0 : count - 2));
          expect(steps.whereType<BounceStep>(), hasLength(count));
          expect(steps.whereType<ExitStep>(), hasLength(count));
          final sides = [for (final e in steps.whereType<EnterStep>()) e.from];
          for (var i = 1; i < sides.length; i++) {
            expect(sides[i], isNot(sides[i - 1]));
          }
          expect(script.script.cast[1 % count].name,
              count > 1 ? 'Figure' : 'Name0');
        });
      }
    }

    test('a layout canvas keeps the front 12 items with script-valid scales',
        () {
      final canvas = backdrops['layout']! as CanvasBackdrop;
      expect(canvas.items, hasLength(ScriptLimits.maxBackdropItems));
      expect(canvas.items.first.figure, const FigureRef('tree2'));
      expect(canvas.items.first.scale, ScriptLimits.minItemScale);
      // Drawn facing right, wanted left: mirrored.
      expect(canvas.items.first.facing, Facing.left);
      expect(canvas.fill, isA<GradientFill>());
    });

    test('an original setup starts in place; an added figure enters', () {
      final script = valid(buildPreviewScript(
        backdrop: const ImageBackdrop(DrawingRef('free')),
        figures: const [
          ShowFigure(
              figure: FigureRef('girl'),
              name: 'Mia',
              speaks: true,
              at: StagePoint(0.3, 0.7),
              scale: 1.6,
              facing: Facing.left),
          ShowFigure(
              figure: FigureRef('ball'),
              acts: false,
              at: StagePoint(0.6, 0.9),
              scale: 0.3),
          ShowFigure(figure: FigureRef('fox-from-d2'), name: 'Fox'),
        ],
        texts: texts,
      ));
      final scene = script.script.scenes.single;
      expect([for (final p in scene.onStage) p.role.value],
          ['figure-1', 'figure-2']);
      expect(scene.onStage.first.facing, Facing.left);
      final steps = flat(scene.timeline);
      expect([for (final e in steps.whereType<EnterStep>()) e.role.value],
          ['figure-3']);
      final scales = steps.whereType<ScaleStep>().toList();
      expect([for (final s in scales) s.factor], [1.6, ScriptLimits.minScale]);
      expect([for (final s in steps.whereType<SayStep>()) s.text],
          ['Welcome!', 'Hi, I am Mia!', 'The end.']);
      // The silent fox wiggles; the ball only bounces along.
      expect([for (final w in steps.whereType<WiggleStep>()) w.role.value],
          ['figure-3']);
      expect(steps.whereType<BounceStep>(), hasLength(3));
    });

    test('more than four figures are rejected', () {
      expect(
          () => buildPreviewScript(
              backdrop: Backdrop.paper,
              figures: [
                for (var i = 0; i < 5; i++) ShowFigure(figure: FigureRef('$i'))
              ],
              texts: texts),
          throwsArgumentError);
    });
  });

  group('showFigure', () {
    test('maps role, name, speech and facing', () {
      final f = showFigure(
          libFigure('a', name: 'Lu', facing: FigureFacing.left),
          facing: FigureFacing.right);
      expect(f.figure, const FigureRef('a'));
      expect((f.name, f.speaks, f.acts, f.facing),
          ('Lu', true, true, Facing.left));
      // Any figure cast in the show acts (ADR-0011); a prop says nothing, so it wiggles.
      final prop = showFigure(libFigure('b', role: SuggestedRole.prop));
      expect(
          (prop.speaks, prop.acts, prop.facing), (false, true, Facing.right));
      final tree = showFigure(libFigure('t', role: SuggestedRole.scenery));
      expect((tree.speaks, tree.acts), (false, true));
      final silent = showFigure(libFigure('c', speaks: false));
      expect(silent.speaks, isFalse);
      // In place of an original setup, only suggested actors act; props stand.
      const at = StagePoint(0.5, 0.8);
      expect(showFigure(libFigure('b', role: SuggestedRole.prop), at: at).acts,
          isFalse);
      expect(showFigure(libFigure('a'), at: at).acts, isTrue);
    });
  });

  group('LibraryTheaterImages', () {
    test('returns sprite and drawing bytes by id, null for missing ones',
        () async {
      final images = LibraryTheaterImages(_FakeLibrary());
      expect(await images.figure(const FigureRef('f')), [1]);
      expect(await images.drawing(const DrawingRef('d')), [2]);
      expect(await images.figure(const FigureRef('x')), isNull);
      expect(await images.drawing(const DrawingRef('x')), isNull);
    });
  });
}

class _FakeLibrary implements DrawingLibrary {
  @override
  Future<Uint8List?> spriteBytes(FigureId id) async =>
      id.value == 'f' ? Uint8List.fromList([1]) : null;

  @override
  Future<Uint8List?> drawingBytes(DrawingId id) async =>
      id.value == 'd' ? Uint8List.fromList([2]) : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
