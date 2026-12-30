// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/resources/resources.dart' show SkyKind;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show StageGeometry;
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart'
    show WeatherLooks;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/stage_sound.dart';
import '../effects/stage_geometry_test.dart' show screens;
import 'scene_looks_test.dart' show catalog;
import 'theater_fakes.dart';
import 'theater_game_test.dart' show pngBytes;
import 'theater_screen_test.dart' show NoImages;

/// The drawn clouds on the built stage (plan drawn-clouds): a stage set screen's flat image
/// with a cloud cut out as a fixed figure (a layer) and one still painted on its plate, played
/// in fair weather (as drawn, at its drawn place) and in a storm (darker, the layer moving, the
/// plate cloud darkened in place), at phone and tablet sizes; a storm step in fair weather; a
/// scene played as drawn.

const _flat = DrawingRef('flat');
const _cloud = FigureRef('fig-cloud');
const _fox = RoleId('fox');

/// The cloud layer stands with its centre at 0.3 and its feet at 0.3 of the flat image (which
/// fills the stage), half the base figure height; the plate cloud lies at 0.6..0.85 × 0.05..0.25.
const _layer = LayerCloud(_cloud, x: 0.3, y: 0.3, scale: 0.5);
const _plate = PlateCloud(SpriteBox(0.6, 0.05, 0.85, 0.25));

class _CloudImages extends NoImages {
  const _CloudImages(this.flat, this.cloud, {this.glowing = false});

  final Uint8List flat, cloud;

  /// Whether the cloud figure is also a light (a thundercloud that glows).
  final bool glowing;

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async =>
      drawing == _flat ? flat : null;

  @override
  Future<FigureImage?> figure(FigureRef figure) async => figure == _cloud
      ? FigureImage(cloud,
          sky: SkyKind.cloud, light: glowing ? LightWords('magic') : null)
      : null;

  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing) async =>
      drawing == _flat ? const [_layer, _plate] : const [];
}

ValidScript _valid(StoryScript script) => switch (validateScript(script)) {
      ValidScript() && final valid => valid,
      InvalidScript(:final issues) => throw StateError('$issues'),
    };

Scene _scene(String id, SceneLook look,
        [List<TimelineStep> steps = const []]) =>
    Scene(
      id: id,
      backdrop: const ImageBackdrop(_flat),
      look: look,
      onStage: const [Placement(role: _fox, at: StagePoint(0.5, 0.9))],
      timeline: [
        ...steps,
        const WaitStep(Duration(seconds: 4)),
        const WaitStep(Duration(seconds: 4)),
      ],
    );

StoryScript _script(List<Scene> scenes) => StoryScript(
      cast: const [
        CastMember(id: _fox, name: 'Fox', figure: FigureRef('fig-fox')),
      ],
      scenes: scenes,
    );

typedef _Cloud = ({
  String origin,
  ui.Rect box,
  double dark,
  double maxDark,
  double moved
});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Opens the theater on [script] and returns its probe once the cloud layer's sprite is
  /// decoded and on stage.
  Future<TheaterProbe> open(WidgetTester tester, Size size, ValidScript script,
      {WeatherLooks weatherLooks = WeatherLooks.automatic,
      bool glowing = false,
      bool Function(TheaterProbe probe)? ready}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    final flat = (await tester.runAsync(() => pngBytes(1600, 900)))!;
    final cloud = (await tester.runAsync(() => pngBytes(200, 100)))!;
    TheaterProbe? probe;
    await tester.pumpWidget(ProviderScope(
      overrides: stageSoundOverrides(),
      key: UniqueKey(),
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TheaterScreen(
          script: script,
          language: 'en-US',
          images: _CloudImages(flat, cloud, glowing: glowing),
          voice: FakeVoice(CallLog()),
          looks: catalog,
          weatherLooks: weatherLooks,
          audience: StoryAudience.adult,
          onProbe: (p) => probe = p,
        ),
      ),
    ));
    // Real images decode outside the fake clock.
    for (var i = 0;
        i < 300 &&
            (probe == null ||
                probe!.sceneIndex == null ||
                !(ready ??
                    (p) => p.clouds.any((c) => c.origin == 'layer'))(probe!));
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(probe, isNotNull);
    return probe!;
  }

  /// Plays on for [seconds] of stage time.
  Future<void> play(WidgetTester tester, double seconds) async {
    for (var t = 0.0; t < seconds; t += 0.05) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  _Cloud origin(TheaterProbe probe, String origin) =>
      probe.clouds.firstWhere((c) => c.origin == origin);

  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets(
        'on a $name a drawn cloud stays as drawn in fair weather and darkens '
        'and drifts in a storm', (tester) async {
      final probe = await open(
          tester,
          size,
          _valid(_script([
            _scene('fair', SceneLook(weather: LookIds.clear)),
            _scene('storm', SceneLook(weather: const LookId('stormy'))),
          ])));
      expect(probe.sceneIndex, 0);
      await play(tester, 2);
      // Fair weather: at its drawn place, as drawn.
      const h = StageGeometry.figureHeight * 0.5;
      final fair = origin(probe, 'layer');
      expect(fair.box.left, closeTo(480 - h, 0.5));
      expect(fair.box.bottom, closeTo(270, 0.5));
      expect(fair.box.width, closeTo(2 * h, 0.5));
      expect((fair.dark, fair.moved), (0.0, 0.0));
      final plate = origin(probe, 'plate');
      expect(plate.box.left, closeTo(960, 0.5));
      expect(plate.box.top, closeTo(45, 0.5));
      expect(plate.box.right, closeTo(1360, 0.5));
      expect(plate.box.bottom, closeTo(225, 0.5));
      expect(plate.dark, 0);
      // The storm.
      for (var i = 0; i < 400 && probe.sceneIndex != 1; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(probe.sceneIndex, 1);
      await play(tester, 3);
      final storm = origin(probe, 'layer');
      expect(storm.dark, closeTo(0.62, 0.01));
      expect(storm.moved, greaterThan(60));
      final dark = origin(probe, 'plate');
      expect(dark.dark, closeTo(0.62, 0.01));
      expect(dark.box.left, closeTo(960, 0.5), reason: 'a plate cloud stays');
      expect(dark.moved, 0);
    });
  }

  testWidgets('a storm step in fair weather darkens and moves the clouds',
      (tester) async {
    final probe = await open(
        tester,
        const Size(844, 390),
        _valid(_script([
          _scene('fair', SceneLook(weather: LookIds.clear), [
            const WaitStep(Duration(seconds: 1)),
            StageEffectStep(const EffectId('weather:storm')),
          ]),
        ])));
    await play(tester, 0.8);
    expect(origin(probe, 'layer').moved, 0);
    await play(tester, 3.5);
    final storm = origin(probe, 'layer');
    expect(storm.maxDark, greaterThan(0.5));
    expect(storm.moved, greaterThan(60));
  });

  testWidgets('a scene played as drawn keeps its clouds still and undarkened',
      (tester) async {
    final probe = await open(
        tester,
        const Size(844, 390),
        _valid(_script([
          _scene(
              'drawn',
              SceneLook(
                  weather: const LookId('stormy'),
                  skyBodies: SkyBodies.asDrawn)),
        ])));
    await play(tester, 3);
    final drawn = origin(probe, 'layer');
    expect((drawn.maxDark, drawn.moved), (0.0, 0.0));
  });

  testWidgets(
      'with weather looks off a downpour step moves the clouds but leaves '
      'them as dark as drawn', (tester) async {
    final probe = await open(
        tester,
        const Size(844, 390),
        _valid(_script([
          _scene('fair', SceneLook(weather: LookIds.clear), [
            StageEffectStep(const EffectId('weather:rain:downpour')),
          ]),
        ])),
        weatherLooks: WeatherLooks.off);
    await play(tester, 3);
    final drawn = origin(probe, 'layer');
    expect(drawn.maxDark, 0);
    expect(drawn.moved, greaterThan(10));
  });

  testWidgets(
      'once the storm\'s own weather has ended, a snow step darkens as snow',
      (tester) async {
    final probe = await open(
        tester,
        const Size(844, 390),
        _valid(_script([
          _scene('storm', SceneLook(weather: const LookId('stormy')), [
            const WaitStep(Duration(seconds: 2)),
            const StageEffectEnd(category: 'weather'),
            const WaitStep(Duration(seconds: 3)),
            StageEffectStep(const EffectId('weather:snow')),
          ]),
        ])));
    await play(tester, 1.8);
    expect(origin(probe, 'layer').dark, closeTo(0.62, 0.01));
    await play(tester, 7);
    expect(origin(probe, 'layer').dark, closeTo(0.15, 0.01));
  });

  for (final glowing in [false, true]) {
    testWidgets(
        'a script\'s canvas cloud ${glowing ? 'that glows stays where it is' : 'drifts'}',
        (tester) async {
      var scenery = 0;
      final probe = await open(
          tester,
          const Size(844, 390),
          _valid(_script([
            Scene(
              id: 'canvas',
              backdrop: CanvasBackdrop(items: const [
                BackdropItem(figure: _cloud, at: StagePoint(0.3, 0.3)),
              ]),
              look: SceneLook(weather: const LookId('stormy')),
              onStage: const [Placement(role: _fox, at: StagePoint(0.5, 0.9))],
              timeline: const [
                WaitStep(Duration(seconds: 4)),
                WaitStep(Duration(seconds: 4)),
              ],
            ),
          ])),
          glowing: glowing,
          ready: (p) => glowing ? ++scenery > 60 : p.clouds.isNotEmpty);
      await play(tester, 3);
      if (glowing) {
        expect(probe.clouds, isEmpty);
      } else {
        expect(origin(probe, 'layer').moved, greaterThan(60));
      }
    });
  }
}
