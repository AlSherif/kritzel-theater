// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show loadGradeShader;
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/theater/stage/scene_looks_test.dart' show catalog;
import '../../features/theater/stage/theater_fakes.dart';
import '../../support/stage_sound.dart';

/// Pictures of the stage's light with the **real shader** (the soft light limit, 2027-01-02): each
/// scene played by the real theater screen on made-up drawings and photographed at one moment, so
/// a change of `stage_grade.frag` is judged on the same picture before and after. The widget
/// tests draw the grade's fallback; with Impeller the test device runs the shader:
///
///     KRITZEL_LIGHT_PICTURES=<folder> flutter test --enable-impeller \
///         test/eval/looks/light_pictures_test.dart
///
/// Skipped unless `KRITZEL_LIGHT_PICTURES` names the folder the PNGs (1600 × 900) go to; it
/// fails without `--enable-impeller` instead of photographing the fallback.
/// `KRITZEL_LIGHT_ONLY` keeps the scenes whose name starts with one of its comma-separated
/// prefixes.
const _fox = RoleId('fox');
const _owl = RoleId('owl');
const _hedgehog = RoleId('hedgehog');
const _tree = RoleId('tree');
const _oak = RoleId('oak');
const _wolf = RoleId('wolf');

const _meadow = DrawingRef('demo-meadow');
const _kitchen = DrawingRef('boy-in-the-kitchen');
const _camp = DrawingRef('night-camp-with-moon');

/// Pencil on paper in grey shade; the photo lies on its side and is turned upright here.
const _greyPaper = DrawingRef('dog-on-a-rug-sideways');

/// The moon cut out of the made-up night camp by its true mask.
const _moon = FigureRef('made-up-moon');

const _three = [
  Placement(role: _fox, at: StagePoint(0.25, 0.85)),
  Placement(role: _owl, at: StagePoint(0.55, 0.82)),
  Placement(role: _hedgehog, at: StagePoint(0.8, 0.88), facing: Facing.left),
];
const _six = [
  Placement(role: _fox, at: StagePoint(0.12, 0.85)),
  Placement(role: _owl, at: StagePoint(0.28, 0.82)),
  Placement(role: _hedgehog, at: StagePoint(0.66, 0.88), facing: Facing.left),
  Placement(role: _tree, at: StagePoint(0.4, 0.8)),
  Placement(role: _oak, at: StagePoint(0.8, 0.84)),
  Placement(role: _wolf, at: StagePoint(0.92, 0.86), facing: Facing.left),
];

StageEffectStep _effect(String id,
        {RoleId? target,
        StagePoint? at,
        LightTarget? source,
        double strength = 0.6,
        Map<String, Object> settings = const {}}) =>
    StageEffectStep(EffectId(id),
        target: target,
        at: at,
        source: source,
        strength: strength,
        settings: EffectSettings(settings));

/// One scene: where it plays, its drawn lights, its look, steps and who stands on stage.
typedef _Case = ({
  DrawingRef drawing,
  List<StageLightSource> lights,
  List<String> setting,
  SceneLook look,
  List<TimelineStep> steps,
  List<Placement> figures,
  bool magicOwl,
});

_Case _case(SceneLook look, List<TimelineStep> steps,
        {DrawingRef drawing = _meadow,
        List<StageLightSource> lights = const [],
        List<String> setting = const [],
        List<Placement> figures = _three,
        bool magicOwl = false}) =>
    (
      drawing: drawing,
      lights: lights,
      setting: setting,
      look: look,
      steps: steps,
      figures: figures,
      magicOwl: magicOwl,
    );

final _lamp =
    PlateLight(const SpriteBox(0.1, 0.45, 0.16, 0.58), LightWords('lamp'));
final _night = SceneLook(time: LookIds.night, weather: LookIds.clear);
final _moonLayer =
    LayerLight(_moon, LightWords('moon'), x: 0.3, y: 0.25, scale: 0.3);

final _cases = <String, _Case>{
  // The developer lab's first scene of the effect looks (`lights_bench.dart`): a lamp, the owl's
  // own glow and two fires.
  'lamp-glow-fires': _case(
      _night,
      [
        _effect('fire',
            target: _owl, settings: const {'sparks': 'on', 'smoke': 'on'}),
        _effect('fire:flames',
            at: const StagePoint(0.4, 0.85), settings: const {'size': 'big'}),
      ],
      lights: [
        _lamp,
        PlateLight(const SpriteBox(0.42, 0.5, 0.5, 0.62),
            LightWords('window', glow: const ['optional'])),
        LayerLight(_moon, LightWords('moon'), x: 0.2, y: 0.25, scale: 0.3),
      ],
      magicOwl: true),
  'one-lamp': _case(_night, const [], lights: [_lamp]),
  'one-fire': _case(_night, [
    _effect('fire:flames', at: const StagePoint(0.42, 0.88)),
  ]),
  'one-glow': _case(_night, [
    _effect('light:lamp', at: const StagePoint(0.45, 0.5), strength: 1),
  ]),
  'campfire': _case(
      _night,
      [
        _effect('fire:flames',
            at: const StagePoint(0.5, 0.9), settings: const {'size': 'big'}),
      ],
      figures: _six),
  'room': _case(_night, const [GlowStep(LightSourceTarget(LookId('window')))],
      drawing: _kitchen,
      setting: const ['kitchen', 'room'],
      figures: const [],
      lights: [
        PlateLight(const SpriteBox(0.394, 0, 0.551, 0.174), LightWords('lamp')),
        PlateLight(
            const SpriteBox(0.294, 0.567, 0.39, 0.663), LightWords('candle')),
        PlateLight(
            const SpriteBox(0.072, 0.133, 0.331, 0.319), LightWords('window')),
      ]),
  // The made-up night camp with its drawn campfire, lantern and moon (their boxes in the photo).
  'night-camp': _case(_night, const [],
      drawing: _camp,
      figures: const [],
      lights: [
        PlateLight(
            const SpriteBox(0.431, 0.596, 0.568, 0.785), LightWords('fire')),
        PlateLight(
            const SpriteBox(0.28, 0.525, 0.378, 0.66), LightWords('lamp')),
        PlateLight(
            const SpriteBox(0.113, 0.122, 0.199, 0.281), LightWords('moon')),
      ]),
  'sunset': _case(
      SceneLook(time: const LookId('sunset'), weather: LookIds.clear),
      const []),
  'sunny-day': _case(
      SceneLook(time: LookIds.day, weather: const LookId('sunny')), const []),
  'pitch-black': _case(
      SceneLook(time: const LookId('pitchBlack'), weather: LookIds.clear),
      const [],
      lights: [_lamp]),
  // Four lights overlapping, three of them in a colour of their own.
  'coloured': _case(_night, [
    _effect('light:lamp', at: const StagePoint(0.5, 0.35), strength: 1),
  ], lights: [
    for (final (x, y, colour) in [
      (0.4, 0.5, 'red'),
      (0.6, 0.5, 'blue'),
      (0.5, 0.66, 'green'),
    ])
      PlateLight(SpriteBox(x - 0.04, y - 0.08, x + 0.04, y + 0.08),
          LightWords('lamp', glow: [colour])),
  ]),
  // A drawn moon as a layer of its own beside a drawn lamp: their glows are drawn over the grade.
  'moon-and-lamp': _case(_night, const [], lights: [
    LayerLight(_moon, LightWords('moon'), x: 0.3, y: 0.3, scale: 0.34),
    PlateLight(const SpriteBox(0.62, 0.4, 0.7, 0.55), LightWords('lamp')),
  ]),
  // A drawn moon is the key of a plain night (owner, 2027-01-02).
  'moon-alone': _case(_night, const [], lights: [_moonLayer]),
  'moon-right': _case(_night, const [], lights: [
    LayerLight(_moon, LightWords('moon'), x: 0.82, y: 0.25, scale: 0.3),
  ]),
  // Its shadows fall away from it: the left, middle and right, and low at the left.
  for (final (name, x, y) in const [
    ('left', 0.18, 0.25),
    ('middle', 0.5, 0.25),
    ('low', 0.1, 0.55),
  ])
    'moon-$name': _case(_night, const [], lights: [
      LayerLight(_moon, LightWords('moon'), x: x, y: y, scale: 0.3),
    ]),
  'moon-and-fire': _case(_night, [
    _effect('fire:flames', at: const StagePoint(0.68, 0.9)),
  ], lights: [
    _moonLayer
  ]),
  // A cut-out lamp and a cut-out moon behind figures: their glow lies over the figures.
  'behind-figures': _case(_night, const [], lights: [
    LayerLight(const FigureRef('demo-tree'), LightWords('lamp'),
        x: 0.62, y: 0.72, scale: 0.9),
    LayerLight(_moon, LightWords('moon'), x: 0.27, y: 0.72, scale: 0.5),
  ]),
  'moonlit-night': _case(
      SceneLook(time: const LookId('moonlitNight'), weather: LookIds.clear),
      const [],
      lights: [_moonLayer]),
  for (final (name, x) in const [('left', 0.18), ('right', 0.82)])
    'moonlit-$name': _case(
        SceneLook(time: const LookId('moonlitNight'), weather: LookIds.clear),
        const [],
        lights: [
          LayerLight(_moon, LightWords('moon'), x: x, y: 0.25, scale: 0.3),
        ]),
  'dusk-moon': _case(
      SceneLook(time: const LookId('dusk'), weather: LookIds.clear), const [],
      lights: [_moonLayer]),
  'blue-hour-moon': _case(
      SceneLook(time: const LookId('blueHour'), weather: LookIds.clear),
      const [],
      lights: [_moonLayer]),
  'day-moon': _case(
      SceneLook(time: LookIds.day, weather: LookIds.clear), const [],
      lights: [_moonLayer]),
  'grey-paper': _case(
      _night,
      [
        _effect('fire:flames', at: const StagePoint(0.68, 0.9)),
        _effect('light:lamp', at: const StagePoint(0.36, 0.3), strength: 1),
      ],
      drawing: _greyPaper,
      figures: const [
        Placement(role: _owl, at: StagePoint(0.55, 0.9)),
      ]),
  // The campfire again, twelve steps of 1/12 s in a row (`_frames`).
  'flicker': _case(
      _night,
      [
        _effect('fire:flames',
            at: const StagePoint(0.5, 0.9), settings: const {'size': 'big'}),
      ],
      figures: _six),
  'drawn-lamp-by-day': _case(
      SceneLook(time: LookIds.day, weather: LookIds.clear), const [],
      lights: [_lamp]),
  'glow-by-day': _case(SceneLook(time: LookIds.day, weather: LookIds.clear), [
    _effect('light:lamp', at: const StagePoint(0.45, 0.5), strength: 1),
  ]),
};

/// Scenes photographed more than once, a step of 1/12 s apart.
const _frames = {'flicker': 12};

/// Pictures made from the made-up photos before the first scene plays (a test's own clock never
/// finishes an image's work).
final _made = <String, Uint8List>{};

Future<ui.Image> _decode(String path) async =>
    (await (await ui.instantiateImageCodec(File(path).readAsBytesSync()))
            .getNextFrame())
        .image;

Future<Uint8List> _painted(
    int width, int height, void Function(Canvas canvas) paint) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final image = await recorder.endRecording().toImage(width, height);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}

Future<void> _makePictures() async {
  if (_made.isNotEmpty) return;
  const photos = 'test/fixtures/drawings/photos';
  final grey = await _decode('$photos/${_greyPaper.id}.jpg');
  _made[_greyPaper.id] = await _painted(grey.height, grey.width, (canvas) {
    canvas
      ..translate(grey.height.toDouble(), 0)
      ..rotate(math.pi / 2)
      ..drawImage(grey, Offset.zero, Paint());
  });
  // The camp's sheet corners (truth.json), near enough a rectangle for a moon.
  final camp = await _decode('$photos/${_camp.id}.jpg');
  final mask = await _decode('$photos/${_camp.id}/masks/5.png');
  final sheet = Rect.fromLTRB(0.053 * camp.width, 0.075 * camp.height,
      0.965 * camp.width, 0.95 * camp.height);
  const moon = Rect.fromLTRB(0.05, 0.04, 0.18, 0.25);
  Rect of(Rect area) => Rect.fromLTRB(
      area.left + moon.left * area.width,
      area.top + moon.top * area.height,
      area.left + moon.right * area.width,
      area.top + moon.bottom * area.height);
  const size = Size(260, 310);
  _made[_moon.id] =
      await _painted(size.width.toInt(), size.height.toInt(), (canvas) {
    final all = Offset.zero & size;
    canvas
      ..saveLayer(all, Paint())
      ..drawImageRect(camp, of(sheet), all, Paint())
      ..saveLayer(
          all,
          Paint()
            ..blendMode = BlendMode.dstIn
            ..colorFilter = const ColorFilter.matrix(
                [1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0]))
      ..drawImageRect(
          mask,
          of(Offset.zero & Size(mask.width.toDouble(), mask.height.toDouble())),
          all,
          Paint())
      ..restore()
      ..restore();
  });
}

/// The demo drawings and the made-up photos, with the lights of [scene].
class _Images implements TheaterImages {
  const _Images(this.scene);

  final _Case scene;

  static const _demo = DemoImages();

  @override
  Future<FigureImage?> figure(FigureRef figure) async {
    if (_made[figure.id] case final made?) return FigureImage(made);
    final image = await _demo.figure(figure);
    if (image == null || figure.id != 'demo-owl' || !scene.magicOwl) {
      return image;
    }
    return FigureImage(image.bytes,
        orientation: image.orientation,
        light: LightWords('magic', glow: const ['changing']));
  }

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async => drawing != _meadow
      ? _made[drawing.id] ??
          File('test/fixtures/drawings/photos/${drawing.id}.jpg')
              .readAsBytesSync()
      : _demo.drawing(drawing);

  @override
  Future<List<int>?> palette(DrawingRef drawing) => _demo.palette(drawing);

  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing) async => const [];

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async => [
        ...await _demo.lights(drawing),
        ...scene.lights,
      ];

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async => null;

  @override
  Future<List<String>> setting(DrawingRef drawing) async => scene.setting;
}

ValidScript _show(String name, _Case scene) {
  const all = {
    _fox: 'demo-fox',
    _owl: 'demo-owl',
    _hedgehog: 'demo-hedgehog',
    _tree: 'demo-tree',
    _oak: 'demo-oak',
    _wolf: 'demo-fox',
  };
  final on = {for (final p in scene.figures) p.role};
  final script = StoryScript(
    cast: [
      for (final MapEntry(key: role, value: figure) in all.entries)
        if (on.contains(role) || (on.isEmpty && role == _fox))
          CastMember(id: role, name: role.value, figure: FigureRef(figure)),
    ],
    scenes: [
      Scene(
        id: name,
        backdrop: ImageBackdrop(scene.drawing),
        look: scene.look,
        onStage: scene.figures,
        timeline: [
          ...scene.steps,
          const WaitStep(Duration(milliseconds: 9000)),
        ],
      ),
    ],
  );
  return switch (validateScript(script)) {
    ValidScript() && final valid => valid,
    InvalidScript(:final issues) => throw StateError(
        '$name: ${[for (final i in issues) '${i.kind.name}@${i.index}']}'),
  };
}

void main() {
  final out = Platform.environment['KRITZEL_LIGHT_PICTURES'];
  final only = Platform.environment['KRITZEL_LIGHT_ONLY']?.split(',');
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the scenes are valid scripts (their inputs hold)', () {
    for (final MapEntry(key: name, value: scene) in _cases.entries) {
      expect(_show(name, scene).script.scenes, hasLength(1), reason: name);
    }
  });

  for (final MapEntry(key: name, value: scene) in _cases.entries) {
    testWidgets('picture $name', (tester) async {
      expect(ui.ImageFilter.isShaderFilterSupported, isTrue,
          reason: 'run it with --enable-impeller');
      tester.view.physicalSize = const Size(1600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final images = _Images(scene);
      await tester.runAsync(() async {
        // The shader's probe draws real images, which a test's own clock never finishes.
        await loadGradeShader();
        await _makePictures();
        await images.drawing(scene.drawing);
        for (final f in ['fox', 'owl', 'hedgehog', 'tree', 'oak']) {
          await images.figure(FigureRef('demo-$f'));
        }
      });
      final key = GlobalKey();
      TheaterProbe? probe;
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
          overrides: stageSoundOverrides(),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: TheaterScreen(
              script: _show(name, scene),
              language: 'en-US',
              images: images,
              voice: FakeVoice(CallLog()),
              looks: catalog,
              audience: StoryAudience.adult,
              onProbe: (p) => probe = p,
            ),
          ),
        ),
      ));
      Future<void> breathe() => tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)));
      for (var i = 0; i < 400 && probe?.sceneIndex == null; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await breathe();
      }
      expect(probe?.sceneIndex, 0);
      final game = tester
          .widget<GameWidget<TheaterGame>>(find.byType(GameWidget<TheaterGame>))
          .game!;
      expect(game.lights.grade.usesShader, isTrue,
          reason: 'the real shader, not its fallback');
      // The same moment in every run: four seconds into the scene.
      for (var i = 0; i < 48; i++) {
        await tester.pump(const Duration(microseconds: 83333));
        await breathe();
      }
      final frames = _frames[name] ?? 1;
      for (var f = 0; f < frames; f++) {
        if (f > 0) {
          await tester.pump(const Duration(microseconds: 83333));
          await breathe();
        }
        final frame = frames == 1 ? '' : '-${'$f'.padLeft(2, '0')}';
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          File('$out/$name$frame.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
      // ignore: avoid_print
      print('LIGHT_PICTURE $name: '
          '${[
        for (final p in probe!.practicals.lit) p.strength.toStringAsFixed(2)
      ]}');
    },
        skip: out == null ||
            out.isEmpty ||
            (only != null && !only.any(name.startsWith)),
        timeout: Timeout.none);
  }
}
