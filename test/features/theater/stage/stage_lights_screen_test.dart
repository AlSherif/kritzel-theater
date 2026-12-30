// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show LightRig, Practical;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/stage_sound.dart';
import '../effects/stage_geometry_test.dart' show screens;
import 'scene_looks_test.dart' show catalog;
import 'theater_fakes.dart';

/// The lights on the theater screen at phone and tablet sizes (plan lights-and-toolkit, T3 and
/// T4): a drawing with a sun, a lamp and an optional window played by day and at night, a glow
/// step on the window, a focus spotlight for a line, a directed light, a colour wash and
/// particles; the probe reads what plays.

const _drawing = DrawingRef('meadow');
const _fox = RoleId('fox');
const _owl = RoleId('owl');

/// Images without bytes (placeholders) whose drawing has a sun, a lamp and an optional window.
class _LitImages implements TheaterImages {
  const _LitImages();

  @override
  Future<FigureImage?> figure(FigureRef figure) async => null;

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async => null;

  @override
  Future<List<int>?> palette(DrawingRef drawing) async => null;

  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing) async => const [];

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async => [
        PlateLight(const SpriteBox(0.8, 0.05, 0.95, 0.3), LightWords('sun')),
        PlateLight(const SpriteBox(0.55, 0.5, 0.6, 0.6), LightWords('lamp')),
        PlateLight(const SpriteBox(0.3, 0.4, 0.38, 0.5),
            LightWords('window', glow: const ['optional'])),
      ];

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async => null;

  @override
  Future<List<String>> setting(DrawingRef drawing) async => const [];
}

ValidScript _show() {
  Scene scene(String id, SceneLook look, List<TimelineStep> timeline) => Scene(
        id: id,
        backdrop: const ImageBackdrop(_drawing),
        look: look,
        onStage: const [
          Placement(role: _fox, at: StagePoint(0.25, 0.85)),
          Placement(role: _owl, at: StagePoint(0.75, 0.85)),
        ],
        timeline: timeline,
      );
  final script = StoryScript(
    cast: const [
      CastMember(id: _fox, name: 'Fox', figure: FigureRef('fig-fox')),
      CastMember(id: _owl, name: 'Owl', figure: FigureRef('fig-owl')),
    ],
    scenes: [
      scene('day', SceneLook(weather: LookIds.clear), const [
        WaitStep(Duration(milliseconds: 800)),
      ]),
      scene('night', SceneLook(time: LookIds.night, weather: LookIds.clear), [
        const WaitStep(Duration(milliseconds: 600)),
        const GlowStep(LightSourceTarget(LookId('window'))),
        const FocusStep(RoleTarget(_owl), hint: FocusKind.spotlight),
        const LightStep(LightSourceTarget(LookId('lamp')), RoleTarget(_fox)),
        WashStep(WashSpec(region: WashRegion.sky), strength: 0.25),
        const ParticlesStep(ParticlesKind.magic,
            from: RoleTarget(_owl), to: RoleTarget(_fox)),
        const SayStep(RoleSpeaker(_fox), 'Look at the owl!'),
        const WaitStep(Duration(milliseconds: 600)),
      ]),
    ],
  );
  return switch (validateScript(script)) {
    ValidScript() && final valid => valid,
    InvalidScript(:final issues) => throw StateError('$issues'),
  };
}

typedef _Lighting = ({
  List<({String word, double shown, bool glows})> sources,
  bool timeLight,
  double shade,
  String? focus,
  bool light,
  bool wash,
  int particles,
});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets('on a $name the lights play by day and at night',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      TheaterProbe? probe;
      // The line lasts a second, so the focus has a line to light.
      final voice = FakeVoice(CallLog(), manual: true);
      await tester.pumpWidget(ProviderScope(
        overrides: stageSoundOverrides(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: TheaterScreen(
            script: _show(),
            language: 'en-US',
            images: const _LitImages(),
            voice: voice,
            looks: catalog,
            onProbe: (p) => probe = p,
          ),
        ),
      ));
      final day = <_Lighting>[], night = <_Lighting>[];
      for (var i = 0;
          i < 400 && probe?.activity != StageActivity.closing;
          i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (voice.lines.isNotEmpty && i % 20 == 0) {
          for (final line in voice.lines) {
            if (!line.done.isCompleted) line.done.complete();
          }
        }
        final p = probe;
        if (p == null || p.activity != StageActivity.idle) continue;
        switch (p.sceneIndex) {
          case 0:
            day.add(p.lighting);
          case 1:
            night.add(p.lighting);
        }
      }
      expect(tester.takeException(), isNull);
      bool glows(_Lighting l, String word) =>
          l.sources.firstWhere((s) => s.word == word).glows;

      // By day the drawn sun glows, the lamp and the window don't.
      final noon = day.last;
      expect(glows(noon, 'sun'), isTrue);
      expect(glows(noon, 'window'), isFalse);

      // At night the lamp glows, the window after its glow step; a focus spotlight darkens the
      // stage for the line, a directed light, the wash and the particles play.
      expect(glows(night.first, 'lamp'), isTrue);
      expect(glows(night.first, 'window'), isFalse);
      expect(night.any((l) => glows(l, 'window')), isTrue);
      expect(night.any((l) => l.focus == 'spotlight' && l.shade > 0.4), isTrue);
      expect(night.any((l) => l.light), isTrue);
      expect(night.any((l) => l.wash), isTrue);
      expect(night.any((l) => l.particles > 0), isTrue);
      // The focus lasts for its line only.
      expect(night.last.focus, isNull);
    });
  }

  // Plan light-sources-and-shapes, T2: each source is a practical of its colour and radius;
  // lightOn is one spot, no beam.
  ValidScript sources() {
    final script = StoryScript(
      cast: const [
        CastMember(id: _fox, name: 'Fox', figure: FigureRef('fig-fox')),
        CastMember(id: _owl, name: 'Owl', figure: FigureRef('fig-owl')),
      ],
      scenes: [
        Scene(
          id: 'night',
          backdrop: const ImageBackdrop(_drawing),
          look: SceneLook(time: const LookId('moonlitNight'), lightOn: _fox),
          onStage: const [
            Placement(role: _fox, at: StagePoint(0.25, 0.85)),
            Placement(role: _owl, at: StagePoint(0.75, 0.85)),
          ],
          timeline: [
            StageEffectStep(const EffectId('light:candle'),
                at: const StagePoint(0.45, 0.6),
                settings: EffectSettings(const {})),
            const WaitStep(Duration(milliseconds: 800)),
            StageEffectStep(const EffectId('light:torch'),
                target: _owl, settings: EffectSettings(const {})),
            const WaitStep(Duration(milliseconds: 1500)),
          ],
        ),
      ],
    );
    return switch (validateScript(script)) {
      ValidScript() && final valid => valid,
      InvalidScript(:final issues) => throw StateError('$issues'),
    };
  }

  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets(
        'on a $name each source is a practical of its colour and radius; '
        'lightOn is one spot', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      TheaterProbe? probe;
      await tester.pumpWidget(ProviderScope(
        overrides: stageSoundOverrides(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: TheaterScreen(
            script: sources(),
            language: 'en-US',
            images: const _LitImages(),
            voice: FakeVoice(CallLog()),
            looks: catalog,
            onProbe: (p) => probe = p,
          ),
        ),
      ));
      Practical? candle, torch;
      final spots = <int>{};
      var names = <String>[];
      var beam = false;
      for (var i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        final p = probe;
        if (p == null || p.sceneIndex != 0) continue;
        beam = beam || p.lighting.light;
        final now = p.practicals;
        candle ??= now.lit.where((l) => l.colour == 0xFFFFBB73).firstOrNull;
        torch ??= now.lit.where((l) => l.rx == 0.17).firstOrNull;
        if (now.names.isNotEmpty) names = now.names;
        if (p.activity == StageActivity.idle) {
          spots.add(now.names.where((n) => n == 'lightOn').length);
        }
        if (torch != null) break;
      }
      expect(tester.takeException(), isNull);
      expect(candle, isNotNull);
      expect(candle!.rx, closeTo(0.34, 1e-9));
      expect(candle.x, closeTo(0.45, 0.01));
      expect(torch, isNotNull);
      expect(torch!.ry, 0.26);
      expect(torch.colour, 0xFFFFF9F2);
      expect(spots, {1});
      expect(names.any((n) => n.startsWith('drawn:lamp')), isTrue);
      expect(beam, isFalse);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  // Plan light-sources-and-shapes, T4: pitch black at phone and tablet sizes.
  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets(
        'on a $name pitch black leaves almost no light, the figures glow and the '
        'lamp reaches 0.7 of its dark-room radius', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final script = StoryScript(
        cast: const [
          CastMember(id: _fox, name: 'Fox', figure: FigureRef('fig-fox')),
          CastMember(id: _owl, name: 'Owl', figure: FigureRef('fig-owl')),
        ],
        scenes: [
          Scene(
            id: 'black',
            backdrop: const ImageBackdrop(_drawing),
            look: SceneLook(time: const LookId('pitchBlack')),
            onStage: const [
              Placement(role: _fox, at: StagePoint(0.15, 0.85)),
              Placement(role: _owl, at: StagePoint(0.85, 0.85)),
            ],
            timeline: const [WaitStep(Duration(milliseconds: 1500))],
          ),
        ],
      );
      final valid = switch (validateScript(script)) {
        ValidScript() && final v => v,
        InvalidScript(:final issues) => throw StateError('$issues'),
      };
      TheaterProbe? probe;
      await tester.pumpWidget(ProviderScope(
        overrides: stageSoundOverrides(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: TheaterScreen(
            script: valid,
            language: 'en-US',
            images: const _LitImages(),
            voice: FakeVoice(CallLog()),
            looks: catalog,
            audience: StoryAudience.adult,
            onProbe: (p) => probe = p,
          ),
        ),
      ));
      LightRig? rig;
      Map<RoleId, double> glows = const {};
      List<Practical> lit = const [];
      for (var i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        final p = probe;
        if (p == null ||
            p.sceneIndex != 0 ||
            p.activity != StageActivity.idle) {
          continue;
        }
        rig = p.rig;
        glows = p.contourGlows;
        lit = p.practicals.lit;
        if (glows.length == 2) break;
      }
      expect(tester.takeException(), isNull);
      expect(rig!.ambientLuminance, lessThan(0.05));
      expect(rig.practicalFalloff, 4);
      expect(glows[_fox], closeTo(0.2, 1e-9));
      expect(glows[_owl], closeTo(0.2, 1e-9));
      final lamp = lit.firstWhere((l) => l.colour == 0xFFFFD0A7);
      expect(lamp.rx, closeTo(0.6 * 0.7, 1e-6));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
