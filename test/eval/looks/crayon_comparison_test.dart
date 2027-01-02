// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects_model.dart'
    show StageDetail;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/theater/stage/scene_looks_test.dart' show catalog;
import '../../features/theater/stage/theater_fakes.dart';
import '../../support/stage_sound.dart';

/// The comparison rig of plan effect-looks (from the spike's rig for plan weather-renderers'
/// Decision 6): each effect kind played by the real theater screen on the demo meadow (made-up
/// drawings only) by day and at night, from the same script, figures, seed and frames. Its two
/// looks (the paper and crayon cut-outs, and the ones that replaced them) were compared in
/// docs/evaluations/effect-looks.md; a later change is compared by running it before and after.
///
/// Skipped unless `KRITZEL_CRAYON_SHOTS` names the folder the PNG frames go to
/// (`<look>/<kind>-<time>/NNN.png`, a 640 × 360 part of the 1280 × 720 stage, 12 a second) with
/// one contact sheet per kind and time (`sheets/<kind>-<time>.png`: the frames under `today`
/// above, when there are any, and those under `new` below, the same frames). `KRITZEL_CRAYON_ONLY` keeps the clips whose kind starts with one
/// of its comma-separated prefixes; `KRITZEL_CRAYON_LOOK` names the look's folder: `new`
/// (the default), or `today` for the run before a change;
/// `KRITZEL_CRAYON_DETAIL` the detail level (`full` by default). `KRITZEL_CRAYON_WINDOW`
/// (`left,top,width,height` of the 1280 × 720 stage) and `KRITZEL_CRAYON_SCALE` frame another
/// part, larger.
const _fox = RoleId('fox');
const _owl = RoleId('owl');

/// One kind: its [steps], played again after [again] seconds (a burst, so a clip has more than
/// one to show).
typedef _Kind = ({List<TimelineStep> steps, double? again});

StageEffectStep _effect(String id,
        {RoleId? target,
        StagePoint? at,
        Map<String, Object> settings = const {}}) =>
    StageEffectStep(EffectId(id),
        target: target,
        at: at,
        strength: 0.8,
        settings: EffectSettings(settings));

_Kind _kind(List<TimelineStep> steps, {double? again}) =>
    (steps: steps, again: again);

final Map<String, _Kind> _kinds = {
  'plain': _kind(const []),
  'hearts': _kind([_effect('magic:hearts', target: _fox)], again: 2.2),
  'confetti': _kind([_effect('magic:confetti', target: _fox)], again: 2.2),
  'leaves': _kind([_effect('weather:leaves')]),
  'wind': _kind([_effect('weather:wind')]),
  'fireflies': _kind([_effect('magic:fireflies', target: _fox)]),
  'stars': _kind([_effect('magic:rising-stars', target: _fox)]),
  'magic': _kind(const [
    ParticlesStep(ParticlesKind.magic,
        from: RoleTarget(_fox), to: RoleTarget(_owl))
  ], again: 3),
  'impact': _kind(const [
    ParticlesStep(ParticlesKind.impact, from: RoleTarget(_fox), directionDeg: 0)
  ], again: 1.6),
  'smoke':
      _kind(const [ParticlesStep(ParticlesKind.smoke, from: RoleTarget(_fox))]),
  // The new effects: they had no look before.
  'fire-flames':
      _kind([_effect('fire:flames', at: const StagePoint(0.42, 0.84))]),
  'fire-figure': _kind([
    _effect('fire',
        target: _fox, settings: const {'sparks': 'on', 'smoke': 'on'})
  ]),
  'fire-breath': _kind([
    _effect('fire:breath', target: _fox, settings: const {'to': 'owl'})
  ], again: 2),
  'fire-burst':
      _kind([_effect('fire:burst', at: const StagePoint(0.4, 0.6))], again: 2),
  'dust': _kind([_effect('dust', target: _fox)], again: 2),
  'sparks': _kind([_effect('sparks', target: _fox)], again: 1.6),
  'smoke-lasting': _kind([
    _effect('smoke',
        at: const StagePoint(0.4, 0.8), settings: const {'size': 'big'})
  ]),
  for (final material in ['dust', 'smoke', 'sparks'])
    'impact-$material':
        _kind([_effect('impact:$material', target: _fox)], again: 1.6),
  for (final material in ['dust', 'sparks', 'smoke', 'fire'])
    'trail-$material': _kind([
      FigureEffectStep(_fox, EffectId('trail:$material'),
          duration: const Duration(milliseconds: 100)),
      const MoveStep(_fox, StagePoint(0.5, 0.8),
          duration: Duration(milliseconds: 1400)),
      const MoveStep(_fox, StagePoint(0.22, 0.8),
          duration: Duration(milliseconds: 1400)),
    ]),
  ..._pairs,
};

/// Every pair of a form and a material (plan effect-forms), by its two words, as
/// `m-<material>-<form>` on the fox, the fountain at a place.
final _pairs = <String, _Kind>{
  for (final material in const [
    'fire', 'smoke', 'sparks', 'dust', 'hearts', 'stars', 'sparkles', //
    'paper', 'leaves', 'water', 'snow', 'bubbles',
  ]) ...{
    'm-$material-lasting': _kind([_effect('lasting:$material', target: _fox)]),
    for (final form in const ['once', 'burst', 'impact'])
      'm-$material-$form':
          _kind([_effect('$form:$material', target: _fox)], again: 3.5),
    'm-$material-trail': _kind([
      FigureEffectStep(_fox, EffectId('trail:$material'),
          duration: const Duration(milliseconds: 100)),
      const MoveStep(_fox, StagePoint(0.5, 0.8),
          duration: Duration(milliseconds: 1400)),
      const MoveStep(_fox, StagePoint(0.22, 0.8),
          duration: Duration(milliseconds: 1400)),
    ]),
  },
  'm-water-fountain':
      _kind([_effect('lasting:water', at: const StagePoint(0.42, 0.84))]),
};

/// The part of the 1280 × 720 stage the frames show, so the pieces are large enough to compare.
final Rect _window = switch (Platform.environment['KRITZEL_CRAYON_WINDOW']
    ?.split(',')
    .map(double.parse)
    .toList()) {
  [final l, final t, final w, final h] => Rect.fromLTWH(l, t, w, h),
  _ => const Rect.fromLTWH(140, 200, 640, 360),
};
final double _scale =
    double.parse(Platform.environment['KRITZEL_CRAYON_SCALE'] ?? '1');

/// The clips' length (frames, 12 a second).
const _frames = 72;

/// The frames a contact sheet shows.
const _sheetFrames = [6, 12, 18, 24, 36, 54];

ValidScript _show(String name, _Kind kind, LookId time) {
  final script = StoryScript(
    cast: const [
      CastMember(id: _fox, name: 'Fox', figure: FigureRef('demo-fox')),
      CastMember(id: _owl, name: 'Owl', figure: FigureRef('demo-owl')),
    ],
    scenes: [
      Scene(
        id: name,
        backdrop: const ImageBackdrop(DrawingRef('demo-meadow')),
        look: SceneLook(time: time, weather: LookIds.clear),
        onStage: const [
          Placement(role: _fox, at: StagePoint(0.3, 0.8)),
          Placement(role: _owl, at: StagePoint(0.54, 0.8)),
        ],
        timeline: [
          const WaitStep(Duration(milliseconds: 250)),
          ...kind.steps,
          if (kind.again case final seconds?) ...[
            WaitStep(Duration(milliseconds: (seconds * 1000).round())),
            ...kind.steps,
          ],
          const WaitStep(Duration(milliseconds: 9000)),
        ],
      ),
    ],
  );
  return switch (validateScript(script)) {
    ValidScript() && final valid => valid,
    InvalidScript(:final issues) => throw StateError('$name: $issues'),
  };
}

void main() {
  final out = Platform.environment['KRITZEL_CRAYON_SHOTS'];
  final only = Platform.environment['KRITZEL_CRAYON_ONLY']?.split(',');
  final look = Platform.environment['KRITZEL_CRAYON_LOOK'] ?? 'new';
  final detail = StageDetail.values
      .byName(Platform.environment['KRITZEL_CRAYON_DETAIL'] ?? 'full');
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the clips are valid scripts (their inputs hold)', () {
    for (final MapEntry(key: name, value: kind) in _kinds.entries) {
      expect(_show(name, kind, LookIds.day).script.scenes.single.timeline,
          hasLength(greaterThan(1)),
          reason: name);
    }
  });

  for (final MapEntry(key: kindName, value: kind) in _kinds.entries) {
    for (final (timeName, time) in [
      ('day', LookIds.day),
      ('night', LookIds.night)
    ]) {
      final clip = '$kindName-$timeName';
      final skip = out == null ||
          out.isEmpty ||
          (only != null && !only.any(kindName.startsWith));
      testWidgets('$look $clip', (tester) async {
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
            overrides: stageSoundOverrides(),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: const Locale('en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: TheaterScreen(
                script: _show(kindName, kind, time),
                language: 'en-US',
                images: const DemoImages(),
                voice: FakeVoice(CallLog()),
                looks: catalog,
                audience: StoryAudience.adult,
                detail: detail,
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
        final dir = Directory('$out/$look/$clip')..createSync(recursive: true);
        var most = 0;
        for (var i = 0; i < _frames; i++) {
          await tester.pump(const Duration(microseconds: 83333));
          await breathe();
          most = math.max(most, probe!.lighting.particles);
          await tester.runAsync(() async {
            final boundary = key.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final whole = await boundary.toImage(pixelRatio: _scale);
            final recorder = ui.PictureRecorder();
            ui.Canvas(recorder)
                .drawImage(whole, -_window.topLeft * _scale, ui.Paint());
            final image = await recorder.endRecording().toImage(
                (_window.width * _scale).toInt(),
                (_window.height * _scale).toInt());
            whole.dispose();
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            image.dispose();
            File('${dir.path}/${'$i'.padLeft(3, '0')}.png')
                .writeAsBytesSync(png!.buffer.asUint8List());
          });
        }
        // The clip shows its effect: without particles the frames compare nothing.
        expect(most, kindName == 'plain' ? 0 : greaterThan(0), reason: clip);
        // ignore: avoid_print
        print('CRAYON_SHOTS $look $clip: at most $most particles');
      }, skip: skip, timeout: Timeout.none);

      testWidgets('sheet $clip', (tester) async {
        await tester.runAsync(() async {
          await _sheet(out!, clip);
        });
      }, skip: skip, timeout: Timeout.none);
    }
  }
}

/// Writes the contact sheet of [clip]: the frames under `today`, when there are any, above the new ones, the
/// same frames ([_sheetFrames]) at half size.
Future<void> _sheet(String out, String clip) async {
  const w = 320.0, h = 180.0, gap = 6.0;
  final looks = [
    for (final look in ['today', 'new'])
      if (Directory('$out/$look/$clip').existsSync()) look
  ];
  if (looks.isEmpty) return;
  final width = _sheetFrames.length * (w + gap) - gap;
  final height = looks.length * (h + gap) - gap;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)
    ..drawRect(Rect.fromLTWH(0, 0, width, height),
        ui.Paint()..color = const Color(0xFFFFFFFF));
  for (final (row, look) in looks.indexed) {
    for (final (column, frame) in _sheetFrames.indexed) {
      final file = File('$out/$look/$clip/${'$frame'.padLeft(3, '0')}.png');
      final codec = await ui.instantiateImageCodec(file.readAsBytesSync());
      final image = (await codec.getNextFrame()).image;
      canvas.drawImageRect(
          image,
          Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
          Rect.fromLTWH(column * (w + gap), row * (h + gap), w, h),
          ui.Paint()..filterQuality = ui.FilterQuality.medium);
      image.dispose();
      codec.dispose();
    }
  }
  final sheet =
      await recorder.endRecording().toImage(width.round(), height.round());
  final png = await sheet.toByteData(format: ui.ImageByteFormat.png);
  sheet.dispose();
  File('$out/sheets/$clip.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
}
