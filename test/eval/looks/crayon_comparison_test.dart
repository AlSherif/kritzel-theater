// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects_model.dart'
    show StageDetail;
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart'
    show EffectsLook;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/theater/stage/scene_looks_test.dart' show catalog;
import '../../features/theater/stage/theater_fakes.dart';

/// Frames of the effect kinds that still have a paper and a crayon look (hearts, confetti,
/// falling leaves, wind's leaves, fireflies, rising stars), played by the real theater screen
/// on the demo meadow by day and at night, for the comparison page of plan weather-renderers'
/// Decision 6. Skipped unless `KRITZEL_CRAYON_SHOTS` names the folder the PNG frames go to
/// (`<kind>-<style>-<time>/NNN.png`: a 640 × 360 part of the 1280 × 720 stage, 12 a second); `KRITZEL_CRAYON_ONLY` keeps the
/// clips whose name starts with one of its comma-separated prefixes.
void main() {
  final out = Platform.environment['KRITZEL_CRAYON_SHOTS'];
  final only = Platform.environment['KRITZEL_CRAYON_ONLY']?.split(',');
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // The part of the 1280 × 720 stage the frames show, so the pieces are large enough to compare.
  const window = Rect.fromLTWH(140, 140, 640, 360);
  const fox = RoleId('fox');
  const owl = RoleId('owl');
  final kinds = <String, EffectId?>{
    'plain': null,
    'hearts': const EffectId('magic:hearts'),
    'confetti': const EffectId('magic:confetti'),
    'leaves': const EffectId('weather:leaves'),
    'wind': const EffectId('weather:wind'),
    'fireflies': const EffectId('magic:fireflies'),
    'stars': const EffectId('magic:rising-stars'),
  };

  ValidScript show(String kind, EffectId? effect, LookId time) {
    final step = effect == null
        ? null
        : StageEffectStep(effect,
            target: kind == 'leaves' || kind == 'wind' ? null : fox,
            strength: 0.8);
    final script = StoryScript(
      cast: const [
        CastMember(id: fox, name: 'Fox', figure: FigureRef('demo-fox')),
        CastMember(id: owl, name: 'Owl', figure: FigureRef('demo-owl')),
      ],
      scenes: [
        Scene(
          id: 's',
          backdrop: const ImageBackdrop(DrawingRef('demo-meadow')),
          look: SceneLook(time: time, weather: LookIds.clear),
          onStage: const [
            Placement(role: fox, at: StagePoint(0.36, 0.86)),
            Placement(role: owl, at: StagePoint(0.7, 0.86)),
          ],
          timeline: [
            const WaitStep(Duration(milliseconds: 600)),
            if (step != null) step,
            // A burst again, so a loop of the clip has something to show.
            if (kind == 'hearts' || kind == 'confetti') ...[
              const WaitStep(Duration(milliseconds: 2200)),
              step!,
            ],
            const WaitStep(Duration(milliseconds: 9000)),
          ],
        ),
      ],
    );
    return switch (validateScript(script)) {
      ValidScript() && final valid => valid,
      InvalidScript(:final issues) => throw StateError('$issues'),
    };
  }

  for (final MapEntry(key: kind, value: effect) in kinds.entries) {
    for (final look in [EffectsLook.paper, EffectsLook.crayon]) {
      for (final (timeName, time) in [
        ('day', LookIds.day),
        ('night', LookIds.night)
      ]) {
        final name = '$kind-${look.name}-$timeName';
        testWidgets(name, (tester) async {
          tester.view.physicalSize = const Size(1280, 720);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.runAsync(() async {
            await const DemoImages().drawing(const DrawingRef('demo-meadow'));
            await const DemoImages().figure(const FigureRef('demo-fox'));
            await const DemoImages().figure(const FigureRef('demo-owl'));
          });
          final key = GlobalKey();
          TheaterProbe? probe;
          await tester.pumpWidget(RepaintBoundary(
            key: key,
            child: ProviderScope(
              key: UniqueKey(),
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                locale: const Locale('en'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: TheaterScreen(
                  script: show(kind, effect, time),
                  language: 'en-US',
                  images: const DemoImages(),
                  voice: FakeVoice(CallLog()),
                  looks: catalog,
                  audience: StoryAudience.adult,
                  effectsLook: look,
                  detail: StageDetail.full,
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
          final dir = Directory('$out/$name')..createSync(recursive: true);
          final frames = kind == 'plain' ? 40 : 120;
          for (var i = 0; i < frames; i++) {
            await tester.pump(const Duration(microseconds: 83333));
            await breathe();
            if (kind == 'plain' && i != frames - 1) continue;
            await tester.runAsync(() async {
              final boundary = key.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
              final whole = await boundary.toImage();
              final recorder = ui.PictureRecorder();
              ui.Canvas(recorder).drawImage(
                  whole, Offset(-window.left, -window.top), ui.Paint());
              final image = await recorder
                  .endRecording()
                  .toImage(window.width.toInt(), window.height.toInt());
              whole.dispose();
              final png =
                  await image.toByteData(format: ui.ImageByteFormat.png);
              image.dispose();
              File('${dir.path}/${'$i'.padLeft(3, '0')}.png')
                  .writeAsBytesSync(png!.buffer.asUint8List());
            });
          }
          // ignore: avoid_print
          print('CRAYON_SHOTS $name ${probe?.activity}');
        },
            skip: out == null ||
                out.isEmpty ||
                (only != null && !only.any(name.startsWith)) ||
                (kind == 'plain' && look == EffectsLook.crayon),
            timeout: Timeout.none);
      }
    }
  }
}
