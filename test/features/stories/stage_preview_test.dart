// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/domain/stage_preview.dart';
import 'package:kritzel_theater/features/stories/domain/stage_set_library.dart';
import 'package:kritzel_theater/features/stories/presentation/stage_theater_images.dart';
import 'package:kritzel_theater/features/stories/presentation/preview_backdrops.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/theater.dart';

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
        FigureOrientation orientation = FigureOrientation.sideRight,
        String drawing = 'd1'}) =>
    Figure(
      id: FigureId(id),
      drawing: DrawingId(drawing),
      role: role,
      name: name,
      speaks: speaks,
      orientation: orientation,
      box: PixelBox(x: 100, y: 100, width: 100, height: 200),
      createdAt: DateTime.utc(2026),
    );

void main() {
  group('buildPreviewScript', () {
    final backdrops = <String, Backdrop>{
      'paper': Backdrop.paper,
      'drawing': const ImageBackdrop(DrawingRef('d1')),
      'canvas': CanvasBackdrop(
        fill: const GradientFill(topArgb: 1, bottomArgb: 2),
        items: [
          for (var i = 0; i < ScriptLimits.maxBackdropItems; i++)
            BackdropItem(
                figure: FigureRef('tree$i'),
                at: StagePoint(i / 12, 0.8),
                scale: ScriptLimits.minItemScale,
                facing: Facing.left),
        ],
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
          libFigure('a', name: 'Lu', orientation: FigureOrientation.sideLeft),
          facing: StageFacing.right);
      expect(f.figure, const FigureRef('a'));
      // The wanted look as is, however the figure is drawn.
      expect((f.name, f.speaks, f.acts, f.facing),
          ('Lu', true, true, Facing.right));
      // Without a wanted look: its drawn look (side: from the heading; others: right).
      expect(
          showFigure(libFigure('l', orientation: FigureOrientation.sideLeft))
              .facing,
          Facing.left);
      expect(
          showFigure(libFigure('t', orientation: FigureOrientation.top(180)))
              .facing,
          Facing.right);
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

  group('StageTheaterImages', () {
    test(
        'returns sprites with their orientation and drawing bytes by id, null '
        'for missing ones', () async {
      final images = StageTheaterImages(_FakeLibrary(), _FakeStageSets());
      final sprite = (await images.figure(const FigureRef('f')))!;
      expect(sprite.bytes, [1]);
      expect(sprite.orientation, const SpriteOrientation(SpriteView.top, 135));
      expect(await images.drawing(const DrawingRef('d')), [2]);
      expect(await images.figure(const FigureRef('x')), isNull);
      expect(await images.drawing(const DrawingRef('x')), isNull);
    });

    test('resolves stage set flats first, then previews, then drawings',
        () async {
      final images =
          StageTheaterImages(_FakeLibrary(), _FakeStageSets(), previews: {
        'preview': Uint8List.fromList([4]),
        'd': Uint8List.fromList([5]),
      });
      expect(await images.drawing(const DrawingRef('flat')), [3]);
      expect(await images.drawing(const DrawingRef('preview')), [4]);
      // A preview of the same name wins over a drawing.
      expect(await images.drawing(const DrawingRef('d')), [5]);
    });
  });
}

class _FakeStageSets implements StageSetLibrary {
  @override
  Future<Uint8List?> flatBytes(FlatId flat) async =>
      flat.value == 'flat' ? Uint8List.fromList([3]) : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeLibrary implements DrawingLibrary {
  @override
  Future<Uint8List?> spriteBytes(FigureId id) async =>
      id.value == 'f' ? Uint8List.fromList([1]) : null;

  @override
  Future<Figure?> figure(FigureId id) async => id.value == 'f'
      ? libFigure('f', orientation: FigureOrientation.top(135))
      : null;

  @override
  Future<Uint8List?> drawingBytes(DrawingId id) async =>
      id.value == 'd' ? Uint8List.fromList([2]) : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
