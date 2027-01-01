// SPDX-License-Identifier: AGPL-3.0-or-later

// The drawn clouds (plan drawn-clouds): what each part of the weather does to them, the
// drift's wrap at the picture's edge, and the component that darkens and moves them.

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart'
    show LookId, SceneLook;
import 'package:kritzel_theater/features/theater/effects/effects_model.dart'
    show AudienceLimits, StageLook;
import 'package:kritzel_theater/features/theater/scene_look/scene_look.dart';
import 'package:kritzel_theater/features/theater/scene_look/scene_look_model.dart'
    show cloudHoldOfStep, downpourDark, noCloudHold, windDrift, wrappedCentre;
import 'package:kritzel_theater/features/theater/looks/looks.dart'
    show resolveSceneLook;

import '../effects/image_draw_recorder.dart';
import '../stage/scene_looks_test.dart' show catalog;

/// The bundled weathers' values.
CloudHold _weather(String id) {
  final w = catalog.weather(id, night: false);
  return (dark: w.cloudDark, drift: w.cloudDrift);
}

Future<ui.Image> _image(int w, int h) {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
      ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  return recorder.endRecording().toImage(w, h);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the weathers\' values (weathers.json)', () {
    test('rain a little, storm strongly, fair weather none', () {
      expect(_weather('cloudy'), (dark: 0.2, drift: 6.0));
      expect(_weather('rainy'), (dark: 0.3, drift: 10.0));
      expect(_weather('snowy'), (dark: 0.15, drift: 6.0));
      expect(_weather('stormy'), (dark: 0.62, drift: 60.0));
      for (final id in ['clear', 'sunny', 'foggy', 'neutral']) {
        expect(_weather(id), noCloudHold, reason: id);
      }
    });

    test('a scene look carries them; the darkening only while graded', () {
      StageLook stageLookOf(String weather, {bool looks = true}) =>
          resolveSceneLook(SceneLook(weather: LookId(weather)),
              catalog: catalog,
              weatherLooks: looks,
              limits: AudienceLimits.asWritten);
      final storm = stageLookOf('stormy');
      expect((storm.cloudDark, storm.cloudDrift), (0.62, 60.0));
      final off = stageLookOf('stormy', looks: false);
      expect((off.cloudDark, off.cloudDrift), (0.0, 60.0),
          reason: '"Weather looks: off" keeps the clouds as drawn, the wind '
              'still blows');
      final fair = stageLookOf('clear');
      expect((fair.cloudDark, fair.cloudDrift), (0.0, 0.0));
    });
  });

  group('cloudHoldOfStep', () {
    CloudHold step(String renderer, {String? variant, double strength = 1}) =>
        cloudHoldOfStep(renderer,
            variant: variant, strength: strength, weather: _weather);

    test('clouds, rain, hail and snow take their weather\'s values', () {
      expect(step('clouds'), _weather('cloudy'));
      expect(step('clouds', variant: 'clouds.storm'), (dark: 0.62, drift: 6.0));
      expect(step('rain'), _weather('rainy'));
      expect(step('rain', variant: 'rain.downpour'),
          (dark: downpourDark, drift: 10.0));
      expect(step('hail'), _weather('rainy'));
      expect(step('snow'), _weather('snowy'));
    });

    test('a wind moves them, a storm\'s wind as the storm', () {
      expect(step('wind', strength: 0.5), (dark: 0.0, drift: windDrift));
      expect(step('wind', strength: 0.9), (dark: 0.0, drift: 60.0));
      expect(step('sparkle'), noCloudHold);
    });
  });

  group('CloudWeather', () {
    test('the larger of each part, along the wind', () {
      final w = CloudWeather.of([
        (dark: 0.3, drift: 10),
        (dark: 0, drift: 30),
      ]);
      expect((w.dark, w.drift, w.step, w.instant), (0.3, 30.0, 1, false));
      expect(
          CloudWeather.of([(dark: 0.2, drift: 6)], directionDeg: 180).step, -1);
      expect(
          CloudWeather.of([(dark: 0.2, drift: 6)], directionDeg: 90).step, 1);
      expect(CloudWeather.of(const []), CloudWeather.still);
    });

    test('reduced motion: still, darkened at once', () {
      final w = CloudWeather.of([(dark: 0.62, drift: 60)], reduceMotion: true);
      expect((w.dark, w.drift, w.instant), (0.62, 0.0, true));
    });
  });

  test('wrappedCentre: a cloud that left at one edge re-enters at the other',
      () {
    expect(wrappedCentre(500, 50, 1000), 500);
    expect(wrappedCentre(1049, 50, 1000), 1049, reason: 'still showing');
    expect(wrappedCentre(1051, 50, 1000), 1051 - 1100);
    expect(wrappedCentre(-51, 50, 1000), -51 + 1100);
  });

  group('DrawnClouds', () {
    late ui.Image image;
    setUpAll(() async => image = await _image(40, 20));

    // The picture at x 100..900 of the view; a cloud 200 wide standing at x 400.
    const picture = ui.Rect.fromLTWH(100, 50, 800, 400);
    SpriteComponent cloud({double x = 400}) => SpriteComponent(
        sprite: Sprite(image),
        size: Vector2(200, 100),
        anchor: Anchor.bottomCenter,
        position: Vector2(x, 200));

    DrawnClouds clouds(CloudWeather Function() weather,
            {List<PositionComponent>? layers}) =>
        DrawnClouds(
            picture: picture,
            layers: layers ?? [cloud()],
            plates: const [ui.Rect.fromLTWH(600, 60, 160, 80)],
            weather: weather);

    void run(DrawnClouds c, double seconds) {
      for (var t = 0.0; t < seconds; t += 0.1) {
        c.update(0.1);
      }
    }

    test('fair weather: as drawn, at its drawn place', () {
      final c = clouds(() => CloudWeather.still);
      run(c, 3);
      final [plate, layer] = c.clouds;
      expect(plate.origin, 'plate');
      expect(plate.box, const ui.Rect.fromLTWH(600, 60, 160, 80));
      expect(layer.origin, 'layer');
      expect(layer.box, const ui.Rect.fromLTWH(300, 100, 200, 100));
      expect((layer.dark, layer.moved), (0.0, 0.0));
      expect((c.children.single as SpriteComponent).paint.colorFilter, isNull);
    });

    test('a storm darkens and moves them; the plate cloud darkens in place',
        () {
      var weather = CloudWeather.still;
      final c = clouds(() => weather);
      c.update(0.1);
      weather = CloudWeather.of([(dark: 0.62, drift: 60)]);
      run(c, 0.5);
      expect(c.dark, inExclusiveRange(0.1, 0.62), reason: 'it eases in');
      run(c, 3);
      expect(c.dark, closeTo(0.62, 1e-9));
      final [plate, layer] = c.clouds;
      expect(plate.box, const ui.Rect.fromLTWH(600, 60, 160, 80));
      expect(plate.moved, 0);
      expect(layer.moved, greaterThan(100));
      expect(layer.box.left, greaterThan(300));
      final filter =
          (c.children.single as SpriteComponent).paint.colorFilter.toString();
      expect(filter, startsWith('ColorFilter.mode'));
      expect(filter, contains('srcATop'));
    });

    test('a wind from the right moves them to the left; they wrap', () {
      final c = clouds(
          () => CloudWeather.of([(dark: 0, drift: 60)], directionDeg: 180),
          layers: [cloud(x: 120)]);
      run(c, 3.5);
      final x = c.children.single as SpriteComponent;
      // Started at 20 (local); it left the picture's left edge and came back at the right.
      expect(x.position.x, greaterThan(400));
      expect(c.clouds.last.moved, greaterThan(120));
    });

    test('a view built in a storm starts darkened and moving', () {
      final c = clouds(() => CloudWeather.of([(dark: 0.62, drift: 60)]));
      c.update(0.1);
      expect(c.dark, closeTo(0.62, 1e-9));
      expect(c.clouds.last.moved, closeTo(6, 1e-6));
    });

    test('reduced motion: darkened at once, never moved', () {
      final c = clouds(
          () => CloudWeather.of([(dark: 0.62, drift: 60)], reduceMotion: true));
      c.update(0.1);
      expect(c.dark, closeTo(0.62, 1e-9));
      run(c, 2);
      expect(c.clouds.last.moved, 0);
    });

    test('a darkened cloud pairs no colour matrix with a blend mode', () {
      final c = clouds(() => CloudWeather.of([(dark: 0.62, drift: 60)]));
      run(c, 2);
      final recorder = ImageDrawRecorder();
      c.renderTree(recorder);
      expect(recorder.paints, isNotEmpty);
      expect(recorder.matrixWithBlend, isEmpty);
      expect(recorder.paints.map((p) => p.blendMode),
          everyElement(ui.BlendMode.srcOver));
    });
  });
}
