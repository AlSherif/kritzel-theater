// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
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
        LayerLight(const FigureRef('demo-oak'), LightWords('moon'),
            x: 0.2, y: 0.32, scale: 0.4),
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
  // The made-up night camp with its drawn campfire, lantern and moon.
  'night-camp': _case(_night, const [],
      drawing: _camp,
      figures: const [],
      lights: [
        PlateLight(
            const SpriteBox(0.414, 0.595, 0.565, 0.811), LightWords('fire')),
        PlateLight(
            const SpriteBox(0.249, 0.514, 0.356, 0.668), LightWords('lamp')),
        PlateLight(
            const SpriteBox(0.066, 0.054, 0.16, 0.235), LightWords('moon')),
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
  'glow-by-day': _case(SceneLook(time: LookIds.day, weather: LookIds.clear), [
    _effect('light:lamp', at: const StagePoint(0.45, 0.5), strength: 1),
  ]),
};

/// The demo drawings and the made-up photos, with the lights of [scene].
class _Images implements TheaterImages {
  const _Images(this.scene);

  final _Case scene;

  static const _demo = DemoImages();

  @override
  Future<FigureImage?> figure(FigureRef figure) async {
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
      ? File('test/fixtures/drawings/photos/${drawing.id}.jpg')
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
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        File('$out/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      });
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
