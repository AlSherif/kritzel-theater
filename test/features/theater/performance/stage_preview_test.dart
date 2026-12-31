// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags, TagCategory, TagSet;
import 'package:kritzel_theater/features/drawings/library/library_model.dart'
    show DescriptionSource, FigureDescription, NormRect;
import 'package:kritzel_theater/features/theater/performance/domain/stage_preview.dart';
import 'package:kritzel_theater/features/theater/performance/presentation/stage_theater_images.dart';
import 'package:kritzel_theater/features/theater/performance/presentation/show_choice.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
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
        {DefaultRole role = DefaultRole.actor,
        String? name,
        bool? speaks,
        FigureOrientation orientation = FigureOrientation.sideRight,
        String drawing = 'd1'}) =>
    Figure(
      id: FigureId(id),
      drawing: DrawingId(drawing),
      defaultRole: role,
      name: name,
      makesSounds: speaks,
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
          expect(steps.whereType<BounceStep>(), isEmpty,
              reason: 'nobody bounces unless asked (owner, 2026-12-14)');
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
      // In place at their size from the start (ADR-0022: placement scale, no scale step).
      expect([for (final p in scene.onStage) p.scale], [1.6, 0.3]);
      final steps = flat(scene.timeline);
      expect([for (final e in steps.whereType<EnterStep>()) e.role.value],
          ['figure-3']);
      expect(steps.whereType<ScaleStep>(), isEmpty);
      expect([for (final s in steps.whereType<SayStep>()) s.text],
          ['Welcome!', 'Hi, I am Mia!', 'The end.']);
      // The silent fox wiggles; the ball only stands; nobody bounces.
      expect([for (final w in steps.whereType<WiggleStep>()) w.role.value],
          ['figure-3']);
      expect(steps.whereType<BounceStep>(), isEmpty);
    });

    test('more than six figures are rejected', () {
      expect(
          () => buildPreviewScript(
              backdrop: Backdrop.paper,
              figures: [
                for (var i = 0; i < 7; i++) ShowFigure(figure: FigureRef('$i'))
              ],
              texts: texts),
          throwsArgumentError);
    });
  });

  group('the drawn sky suggests the show\'s time (owner, 2026-12-31)', () {
    /// The look on drawing `d`, which shows [painted] on its plate and [cutOuts], with [chosen]
    /// playing; `sun` and `moon` are figures with that light word, `f` has none.
    Future<SceneLook> lookOn(List<String> painted,
        {List<String> cutOuts = const [],
        List<String> chosen = const ['f']}) async {
      final library = _FakeLibrary(lightKinds: painted);
      return valid(buildPreviewScript(
        backdrop: const ImageBackdrop(DrawingRef('d')),
        figures: [for (final id in chosen) ShowFigure(figure: FigureRef(id))],
        texts: texts,
        lightKinds: [
          ...await drawingLightKinds(const DrawingId('d'),
              [for (final id in cutOuts) FigureId(id)], library),
          ...await figureLightKinds(
              [for (final id in chosen) FigureId(id)], library),
        ],
      )).script.scenes.single.look;
    }

    final night = SceneLook(time: LookIds.night);

    test('a moon or stars without a sun: night', () async {
      expect(await lookOn(const ['moon']), night);
      expect(await lookOn(const ['star', 'lamp']), night);
      expect(await lookOn(const [], cutOuts: const ['moon']), night,
          reason: 'the whole drawing still shows a cut-out moon');
      expect(await lookOn(const [], chosen: const ['moon']), night);
    });

    test('a sun, both, other lights or none: the plain day', () async {
      for (final kinds in [
        const ['sun'],
        const ['sun', 'moon'],
        const ['lamp'],
        const <String>[],
      ]) {
        expect(await lookOn(kinds), SceneLook.plain, reason: '$kinds');
      }
    });

    test('a cut-out sun and a sun that plays keep the day', () async {
      expect(await lookOn(const ['star'], cutOuts: const ['sun']),
          SceneLook.plain);
      expect(
          await lookOn(const ['moon'], chosen: const ['sun']), SceneLook.plain,
          reason: 'at night the sun would be hidden');
    });

    test('a way\'s tile shows its plate\'s lights', () async {
      final library = _FakeLibrary(lightKinds: const ['sun']);
      // `plate-d` is a plate of drawing `d`; `f` belongs to another one; `x` is gone.
      expect(
          await plateLightKinds(
              const [FigureId('plate-d'), FigureId('f'), FigureId('x')],
              library),
          ['sun']);
      expect(library.askedPlates, const [FigureId('plate-d'), FigureId('f')]);
    });

    test('lights that can\'t be read give no hint', () async {
      final library = _FakeLibrary(lightKinds: const ['moon'], broken: true);
      expect(
          await drawingLightKinds(
              const DrawingId('d'), const [FigureId('moon')], library),
          isEmpty);
      expect(
          await plateLightKinds(const [FigureId('plate-d')], library), isEmpty);
    });
  });

  group('showFigure', () {
    test('maps name, makes sounds and the drawn look; every extra acts', () {
      final f = showFigure(
          libFigure('a', name: 'Lu', orientation: FigureOrientation.sideLeft));
      expect(f.figure, const FigureRef('a'));
      expect((f.name, f.speaks, f.acts, f.facing),
          ('Lu', true, true, Facing.left));
      expect(f.at, isNull, reason: 'an extra enters');
      // Its drawn look (side: from the heading; others: right).
      expect(
          showFigure(libFigure('t', orientation: FigureOrientation.top(180)))
              .facing,
          Facing.right);
      // Any figure cast in the show acts (ADR-0011): it says hello if it makes sounds, else it
      // wiggles, whatever its default role.
      final ball = showFigure(libFigure('b', role: DefaultRole.movable));
      expect(
          (ball.speaks, ball.acts, ball.facing), (false, true, Facing.right));
      final tree = showFigure(libFigure('t', role: DefaultRole.fixed));
      expect((tree.speaks, tree.acts), (false, true));
      final talkingTree =
          showFigure(libFigure('o', role: DefaultRole.fixed, speaks: true));
      expect((talkingTree.speaks, talkingTree.acts), (true, true));
      final silent = showFigure(libFigure('c', speaks: false));
      expect(silent.speaks, isFalse);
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
      // Plan mouths: the mouth the parts request found, as the theater's own box.
      expect(sprite.mouth, const SpriteBox(0.4, 0.3, 0.6, 0.4));
      expect((await images.figure(const FigureRef('g')))!.mouth, isNull);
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

class _FakeStageSets implements StageSetCatalog {
  @override
  Future<Uint8List?> flatBytes(DrawingRef flat) async =>
      flat.id == 'flat' ? Uint8List.fromList([3]) : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeLibrary implements FigureCatalog {
  _FakeLibrary({this.lightKinds = const [], this.broken = false});

  /// The plate each `lights` call asked for (null: the automatic plate).
  final askedPlates = <FigureId?>[];

  /// Every read of lights and descriptions fails.
  final bool broken;

  /// The light words the scan found on drawing `d`.
  final List<String> lightKinds;

  @override
  Future<List<DrawingLight>> lights(DrawingId id, {FigureId? plate}) async {
    if (broken) throw StateError('unreadable');
    askedPlates.add(plate);
    return [
      if (id.value == 'd')
        for (final (i, kind) in lightKinds.indexed)
          DrawingLight(
              box: NormRect(0.1, 0.1, 0.2, 0.2),
              light: LightTags(kind),
              finding: i),
    ];
  }

  @override
  Future<Uint8List?> spriteBytes(FigureId id) async =>
      id.value == 'f' || id.value == 'g' ? Uint8List.fromList([1]) : null;

  @override
  Future<Figure?> figure(FigureId id) async => switch (id.value) {
        'f' => libFigure('f', orientation: FigureOrientation.top(135)),
        'g' => libFigure('g'),
        'plate-d' => libFigure('plate-d', drawing: 'd'),
        _ => null,
      };

  @override
  Future<FigureMetadata?> figureMetadata(FigureId id) async {
    if (broken) throw StateError('unreadable');
    return switch (id.value) {
      'f' => FigureMetadata(
          description: FigureDescription(
              mouth: NormRect(0.4, 0.3, 0.6, 0.4),
              source: DescriptionSource.ai)),
      'sun' || 'moon' => FigureMetadata(
          description: FigureDescription(
              tags: TagSet({
                TagCategory.lightsource: [id.value],
              }),
              source: DescriptionSource.ai)),
      _ => null,
    };
  }

  @override
  Future<Uint8List?> drawingBytes(DrawingId id) async =>
      id.value == 'd' ? Uint8List.fromList([2]) : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
