// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show StageDetail;
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'support/lights_shows.dart';
import 'support/stage_clock.dart';
import 'package:kritzel_theater/features/theater/weather/domain/light_bow.dart'
    show bowOf;

/// The glowing rainbow on a real device (plan weather-renderers; split from
/// `lights_stage_test.dart` with `lights_weather_test.dart`, so each file stays well under the
/// runner's per-file attempt limit on a slow emulator): a code-built show on the sample pack's
/// street (installed from the app's assets, offline), a clear morning that asks for the glowing
/// rainbow. Its glints show while it appears, and two screenshots, before and after, show that
/// the GPU draws it (the colour at the bow's place changes). Then the boats sample as shipped,
/// whose morning shower ends with a rainbow (plan writer-lights).
void main() {
  final (:binding, :report) = lightsTestSetUp();

  testWidgets(
      'the glowing rainbow with its glints, drawn on screen (plan '
      'weather-renderers)', (tester) async {
    await binding.convertFlutterSurfaceToImage();
    final show =
        await sampleShow(tester, 'sample-story-street-en', _glowingBowShow);
    TheaterProbe? probe;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: show.container,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // CI's emulators start with animations off (reduced motion: no glints, no shimmer);
        // this test is about them.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: false),
          child: child!,
        ),
        home: TheaterScreen(
            script: show.script,
            language: 'en-US',
            images: show.images,
            detail: StageDetail.full,
            audience: StoryAudience.adult,
            onProbe: (p) => probe = p),
      ),
    ));
    // CI's emulators draw the graded stage at a few frames a second and stall for seconds: a
    // frame plays at most [stageFrameCap] of the show, and the test waits by the show's time.
    final (:stage, :game) = await cappedStage(tester, () => probe);
    Future<void> until(String what, bool Function() found) =>
        untilPlayed(tester, game, what, found);
    Future<List<int>> shoot(String name, bool Function(TheaterProbe) condition,
            {void Function()? each}) =>
        shootPlayed(binding, tester, game, stage, name, condition, each: each);

    // The glowing rainbow: before and after, its glints while it appears. The show starts
    // with this scene: the before shot waits until the opening's cover is gone (the scene is
    // idle while the cover still holds), so the two shots differ by the bow alone.
    final before = await shoot(
        'weather-before-glowing-bow',
        (p) =>
            p.sceneIndex == 0 &&
            p.activity == StageActivity.idle &&
            p.transitionCovered < 0.05);
    var glints = 0;
    await until('the glowing bow appears', () {
      glints = math.max(glints, stage.look.rainbowGlints);
      // The glints come and go over its first two seconds, longer than a capped frame.
      return stage.look.rainbow &&
          stage.look.rainbowStrength > 1.2 &&
          glints > 0;
    });
    final after = await shoot('weather-glowing-bow',
        (p) => p.look.rainbow && p.look.rainbowStrength > 1.25);
    report('weather: glowing bow ${stage.look}; glints seen $glints');
    expect(stage.look.rainbowBows, 2);
    expect(glints, greaterThan(0));
    report('weather: '
        '${await _expectBowOnScreen(before, after, tester, game)}');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
  });

  // The sample pack's new light (plan writer-lights, Decision 7): the boats as shipped.
  testWidgets(
      'the sample stories\' new light: the morning shower ends with a '
      'rainbow (plan writer-lights)', (tester) async {
    const name = 'sample-boats-rainbow';
    final (:stage, :script, :rained) = await sampleLightAt(
        binding,
        tester,
        'sample-story-boats-en',
        name,
        (p) =>
            p.sceneIndex == 0 &&
            p.transitionCovered < 0.05 &&
            p.look.rainbow &&
            p.look.rainbowStrength > 0.9 &&
            p.weather.rain < 5);
    final first = script.script.scenes.first.look;
    report('$name: ${first.weather.id} ${first.time.id}, key arc '
        '${stage.rig.key.arc.toStringAsFixed(0)}, rained $rained, ${stage.look}');
    expect((first.weather.id, first.time.id), ('rainy', 'morning'));
    expect(rained, greaterThan(0), reason: 'the scene opens in the rain');
    // The morning's key from the sun drawn at the top right, which the stage set's chosen plate
    // keeps painted (review "Lights & stage" H4; before: the time's own place on the left, an
    // arc under 60).
    expect(stage.rig.key.arc, greaterThan(90));
    expect([for (final sun in stage.suns) sun.origin], ['plate']);
    stage.resume();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
  });
}

/// One scene on [sample]'s cast and first stage (outdoors: a room has no sun to make a bow): a
/// clear morning that asks for the glowing rainbow.
StoryScript _glowingBowShow(StoryScript sample) {
  final first = sample.scenes.first;
  Scene scene(String id, SceneLook look, List<TimelineStep> steps) => Scene(
        id: id,
        look: look,
        backdrop: first.backdrop,
        onStage: first.onStage,
        timeline: steps,
      );
  return StoryScript(
    style: sample.style,
    cast: sample.cast,
    scenes: [
      scene('glowing',
          SceneLook(time: const LookId('morning'), weather: LookIds.clear), [
        const WaitStep(Duration(seconds: 2)),
        StageEffectStep(EffectIds.weatherRainbow,
            variant: const LookId('rainbow.glowing')),
        const WaitStep(Duration(seconds: 8)),
      ]),
    ],
  );
}

/// Checks on two device screenshots that the GPU draws the glowing bow (plan
/// weather-renderers): the colour at the main bow's top and on its legs changes between [before]
/// and [after] (the bow multiplies and screens the picture inside the grade's layer).
Future<String> _expectBowOnScreen(List<int> before, List<int> after,
    WidgetTester tester, TheaterGame game) async {
  final origin = tester.getTopLeft(find.byType(GameWidget<TheaterGame>));
  final ratio = tester.view.devicePixelRatio;
  ui.Offset screen(double x, double y) {
    final p = game.camera.localToGlobal(Vector2(x, y));
    return (origin + ui.Offset(p.x, p.y)) * ratio;
  }

  Future<ByteData> decode(List<int> png) async {
    final codec = await ui.instantiateImageCodec(Uint8List.fromList(png));
    final image = (await codec.getNextFrame()).image;
    final data = (await image.toByteData())!;
    image.dispose();
    return data;
  }

  final codec = await ui.instantiateImageCodec(Uint8List.fromList(after));
  final frame = (await codec.getNextFrame()).image;
  final width = frame.width, height = frame.height;
  frame.dispose();
  final a = await decode(before), b = await decode(after);
  final picture = game.grade.picture;
  final bow = bowOf(game.grade.shownRig.key.arc, (
    left: picture.left,
    top: picture.top,
    width: picture.width,
    height: picture.height
  ));
  // The mean change of the colour channels in a patch around (x, y) (stage units).
  double change(double x, double y) {
    final p = screen(x - 14, y - 6), q = screen(x + 14, y + 6);
    var sum = 0.0;
    var n = 0;
    for (var py = math.max(0, p.dy.round());
        py <= math.min(height - 1, q.dy.round());
        py++) {
      for (var px = math.max(0, p.dx.round());
          px <= math.min(width - 1, q.dx.round());
          px++) {
        final o = (py * width + px) * 4;
        for (var c = 0; c < 3; c++) {
          sum += (a.getUint8(o + c) - b.getUint8(o + c)).abs();
        }
        n++;
      }
    }
    expect(n, greaterThan(0), reason: 'the bow\'s patch is off the screenshot');
    return sum / n;
  }

  final r = bow.radius * 0.95;
  final top = change(bow.cx, bow.cy - r);
  final leg = math.max(change(bow.cx - r * 0.7071, bow.cy - r * 0.7071),
      change(bow.cx + r * 0.7071, bow.cy - r * 0.7071));
  final numbers = 'the bow on screen: colour change at its top '
      '${top.toStringAsFixed(1)}, on a leg ${leg.toStringAsFixed(1)}';
  expect(math.max(top, leg), greaterThan(6),
      reason: '$numbers: the GPU drew no bow');
  return numbers;
}
