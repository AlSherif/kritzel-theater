// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flame/game.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show CastLightKind, StageDetail;
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/stage_sound.dart';
import 'support/lights_shows.dart';
import 'support/stage_clock.dart';
import 'support/stage_orientation.dart' show takeFreshScreenshot;

/// The stage's light rig on a real device (split from one file with `lights_weather_test.dart`,
/// `lights_rainbow_test.dart` and `lights_samples_test.dart`, so each stays well under the
/// runner's per-file attempt limit on a slow emulator).
///
/// The moving sun of plan light-rig: a code-built two-scene story on the sample pack's kitchen
/// (installed from the app's assets, offline). The first scene is a `morning` and plays
/// `transition:day-to-night`: the key light travels through the times of the day between, so
/// the probe's key arc rises without going back from the morning's to the evening's, a figure's
/// cast shadow changes its side once (from the key's left to its right), and then the moon
/// drawn in the kitchen's window takes over as the night's key (ADR-0036, amendment of
/// 2027-01-02; the show plays without the room's words, so as outdoors). The second scene is a
/// night. The arcs and the sides seen go into the job
/// summary. It plays twice, at the pinned detail levels full and lean (plan
/// lit-figures-and-shadows): the probe reports the level and the child lit from the left in the
/// morning and by the moon at night. Then a light a chosen plate kept painted (review H4) and the pitch
/// black room (plan light-sources-and-shapes).
void main() {
  final (:binding, :report) = lightsTestSetUp();

  testWidgets('a change of time moves the key along the arc; shadows follow',
      (tester) async {
    final (:container, :script, :images) =
        await sampleShow(tester, 'sample-story-kitchen-en', _lightsShow);

    Future<void> until(String what, bool Function() found,
        {Duration limit = const Duration(seconds: 90)}) async {
      final clock = Stopwatch()..start();
      while (!found()) {
        if (clock.elapsed > limit) fail('$what: not within $limit');
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    /// Plays the show at the pinned detail [level] (plan lit-figures-and-shadows: full and
    /// lean, the level reported through the probe).
    Future<void> show(StageDetail level) async {
      TheaterProbe? probe;
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          // CI's emulators start with animations off, which the stage reads as reduced motion
          // (a plain cross-fade, no travelling key); this test is about the moving sun.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: false),
            child: child!,
          ),
          home: TheaterScreen(
              script: script,
              language: 'en-US',
              images: images,
              detail: level,
              onProbe: (p) => probe = p),
        ),
      ));
      await until('stage loaded', () => probe != null);
      final stage = probe!;
      final game = tester
          .widget<GameWidget<TheaterGame>>(find.byType(GameWidget<TheaterGame>))
          .game!
        ..maxFrameStep = stageFrameCap;
      Future<void> waitFor(String what, bool Function() found,
              {double within = 30}) =>
          untilPlayed(tester, game, what, found, within: within);

      // The morning: its key low on the left, the child's shadow to the right.
      await waitFor(
          'morning',
          () =>
              stage.sceneIndex == 0 &&
              stage.activity == StageActivity.idle &&
              (stage.rig.key.arc - 28).abs() < 0.5);
      report('${level.name}: morning: ${stage.rig.key}');
      // The level pinned, reported through the probe; the morning's key lights the child
      // from the left (its light map drawn except at minimal).
      expect(stage.detail, level);
      final lit = stage.figureLights[_child];
      report('${level.name}: the child\'s light $lit');
      expect(lit?.side, 'left');
      await waitFor('the child\'s light map',
          () => stage.figureLights[_child]?.mapped ?? false,
          within: 10);

      // The change of time: sample the key's arc and the child's shadow every frame. A frame
      // plays at most [stageFrameCap] of the eight seconds' travel (a stalled emulator frame no
      // longer jumps from the shadow on the right to the night), so both sides are seen.
      final arcs = <double>[];
      final sides = <int>[];
      await waitFor('night', () {
        final key = stage.rig.key;
        // The sun has gone: the light is the drawn moon's now.
        if (key.moon) return stage.sceneIndex == 0;
        final arc = key.arc;
        if (arcs.isEmpty || arc != arcs.last) arcs.add(arc);
        final shadow = [
          for (final s in game.shadows.shadows)
            if (s.role == _child && s.light?.kind == CastLightKind.key) s
        ].firstOrNull;
        final shear = shadow?.shadow.shear ?? 0;
        if (shear.abs() > 0.05) {
          final side = shear.sign.toInt();
          if (sides.isEmpty || sides.last != side) sides.add(side);
        }
        return false;
      });
      report(
          '${level.name}: arcs (${arcs.length}): ${arcs.first.toStringAsFixed(1)} … '
          '${arcs.last.toStringAsFixed(1)}; shadow sides $sides');
      for (var i = 1; i < arcs.length; i++) {
        expect(arcs[i], greaterThanOrEqualTo(arcs[i - 1] - 1e-6),
            reason: 'the arc never goes back (${arcs[i - 1]} → ${arcs[i]})');
      }
      expect(arcs.first, lessThan(90));
      expect(arcs.last, greaterThan(170));
      expect(arcs.length, greaterThanOrEqualTo(5), reason: 'it travelled');
      expect(sides, [1, -1], reason: 'the shadow changes its side once');

      // The night's rig once the change has arrived: the same rig the second scene, a night,
      // starts with (both resolved by the theater from the definitions), with the drawn moon,
      // on the left, as its gentle key. Colours within a step of rounding.
      bool near(int a, int b) => [16, 8, 0]
          .every((s) => (((a >> s) & 0xFF) - ((b >> s) & 0xFF)).abs() <= 2);
      // The moon took over in the travel's last seconds; the scene waits nine seconds more.
      final settled = game.played + 5;
      await waitFor('the night settled', () => game.played >= settled);
      expect(stage.sceneIndex, 0);
      final night = stage.rig;
      report('${level.name}: night: $night');
      report('${level.name}: night: the child\'s light '
          '${stage.figureLights[_child]}');
      expect(night.key.moon, isTrue, reason: 'the drawn moon lights the night');
      expect(night.key.strength, closeTo(0.15, 0.01));
      expect(night.key.arc, lessThan(90), reason: 'it hangs on the left');
      // At 73° it stands high enough to light the child from above.
      expect(stage.figureLights[_child]?.side, 'above');
      expect(night.darkness, greaterThan(0.3));
      expect(stage.suns.length, lessThanOrEqualTo(1));

      await waitFor('the second scene', () => stage.sceneIndex == 1);
      await tester.pump(const Duration(milliseconds: 500));
      final second = stage.rig;
      report('${level.name}: second scene: $second');
      expect(near(night.sky, second.sky), isTrue,
          reason: '${night.sky} / ${second.sky}');
      expect(near(night.ground, second.ground), isTrue,
          reason: '${night.ground} / ${second.ground}');
      expect(second.key.arc, closeTo(night.key.arc, 0.5));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 300));
    }

    await show(StageDetail.full);
    await show(StageDetail.lean);
  });

  // The sample pack's street on its stage set: the chosen plate `sample-street-plate-7-8-9-10`
  // painted out only the cars and the two children, so the cut-out sun and street lamp are
  // still painted on it and play as plate lights (review "Lights & stage" H4).
  testWidgets('a light a chosen plate kept painted is lit (review H4)',
      (tester) async {
    await binding.convertFlutterSurfaceToImage();
    final show =
        await sampleShow(tester, 'sample-story-street-en', _keptLightsShow);
    TheaterProbe? probe;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: show.container,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TheaterScreen(
            script: show.script,
            language: 'en-US',
            images: show.images,
            audience: StoryAudience.adult,
            onProbe: (p) => probe = p),
      ),
    ));
    // CI's emulators draw the graded stage at a few frames a second: wait by time, and arm
    // each pause before the show reaches its moment.
    Future<void> until(String what, bool Function() found,
        {Duration limit = const Duration(seconds: 90)}) async {
      final clock = Stopwatch()..start();
      while (!found()) {
        if (clock.elapsed > limit) fail('$what: not within $limit');
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await until('stage loaded', () => probe != null);
    final stage = probe!;
    Future<void> shoot(String name, bool Function(TheaterProbe) condition,
        {Duration limit = const Duration(seconds: 90)}) async {
      var done = false;
      unawaited(stage.pauseWhen(condition).then((_) => done = true));
      final clock = Stopwatch()..start();
      while (!done) {
        if (clock.elapsed > limit) {
          fail('$name: not within $limit (suns ${stage.suns}, lights '
              '${stage.practicals.names})');
        }
        await tester.pump(const Duration(milliseconds: 16));
      }
      await takeFreshScreenshot(binding, tester, name);
      stage.resume();
    }

    // 1. Noon: the drawn sun on the plate is the one sun, and the key.
    await shoot(
        'kept-light-street-noon',
        (p) =>
            p.sceneIndex == 0 &&
            p.activity == StageActivity.idle &&
            p.transitionCovered < 0.05 &&
            p.suns.isNotEmpty);
    final suns = stage.suns;
    report('kept lights: noon suns $suns, key ${stage.rig.key}');
    expect(suns, hasLength(1));
    expect(suns.single.origin, 'plate');
    expect(suns.single.repeated, isFalse);

    // 2. Night, the lamp asked to glow: the drawn street lamp lights its place, and the drawn
    // sun no longer glows (its glow fades out over 1.2 s of stage time: wait for it).
    bool lampLit(TheaterProbe p) =>
        p.sceneIndex == 1 &&
        p.transitionCovered < 0.05 &&
        p.practicals.names.any((n) => n.startsWith('drawn:lamp'));
    await until('the night with its lamp', () => lampLit(stage));
    final settle = Stopwatch()..start();
    while (settle.elapsed < const Duration(seconds: 3)) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await shoot('kept-light-street-night', lampLit);
    report('kept lights: night lights ${stage.practicals.names}, sources '
        '${stage.lighting.sources}');
    expect(
        stage.practicals.names.any((n) => n.startsWith('drawn:lamp')), isTrue);
    expect([
      for (final s in stage.lighting.sources)
        if (s.word == 'sun') s.glows
    ], [
      false
    ], reason: 'a drawn sun glows by day only');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets(
      'pitch black: the figures glow, a drawn lamp lights its place, a torch '
      'lights its role and takes its glow (plan light-sources-and-shapes)',
      (tester) async {
    final script = switch (validateScript(_pitchBlackShow())) {
      ValidScript() && final valid => valid,
      InvalidScript(:final issues) => throw StateError('$issues'),
    };
    TheaterProbe? probe;
    await tester.pumpWidget(ProviderScope(
      overrides: stageSoundOverrides(),
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TheaterScreen(
            script: script,
            language: 'en-US',
            images: const _LampImages(),
            audience: StoryAudience.adult,
            onProbe: (p) => probe = p),
      ),
    ));
    // CI's emulators draw the dark stage at a few frames a second: wait by time.
    Future<void> until(String what, bool Function() found,
        {Duration limit = const Duration(seconds: 90)}) async {
      final clock = Stopwatch()..start();
      while (!found()) {
        if (clock.elapsed > limit) fail('$what: not within $limit');
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await until('stage loaded', () => probe != null);
    final stage = probe!;
    await until(
        'both figures glow',
        () =>
            stage.sceneIndex == 0 &&
            stage.activity == StageActivity.idle &&
            stage.contourGlows.length == 2);
    report('pitch black: ${stage.rig}; glows ${stage.contourGlows}; '
        'lights ${stage.practicals.names}');
    expect(stage.rig.ambientLuminance, lessThan(0.05));
    expect(
        stage.practicals.names.any((n) => n.startsWith('drawn:lamp')), isTrue);
    await until('the torch on the owl',
        () => stage.practicals.lit.any((l) => l.rx == 0.17));
    await until(
        'the owl\'s glow gone', () => !stage.contourGlows.containsKey(_owl),
        limit: const Duration(seconds: 10));
    report('torch: glows ${stage.contourGlows}');
    expect(stage.contourGlows[_fox], greaterThan(0));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
  });
}

/// Two scenes on [sample]'s cast and first stage (the street's stage set): a clear noon, then a
/// night that asks the drawn street lamp to glow (its glow word is `optional`).
StoryScript _keptLightsShow(StoryScript sample) {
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
      scene('noon',
          SceneLook(time: const LookId('noon'), weather: LookIds.clear), [
        const WaitStep(Duration(seconds: 6)),
      ]),
      scene('night', SceneLook(time: LookIds.night, weather: LookIds.clear), [
        GlowStep(const LightSourceTarget(LookId('lamp'))),
        const WaitStep(Duration(seconds: 8)),
        const WaitStep(Duration(seconds: 8)),
      ]),
    ],
  );
}

const _fox = RoleId('fox');
const _owl = RoleId('owl');
const _room = DrawingRef('room');

/// A pitch black room with a drawn lamp on the left; the torch comes on the owl on the right.
StoryScript _pitchBlackShow() => StoryScript(
      cast: const [
        CastMember(id: _fox, name: 'Fox', figure: FigureRef('fig-fox')),
        CastMember(id: _owl, name: 'Owl', figure: FigureRef('fig-owl')),
      ],
      scenes: [
        Scene(
          id: 'black',
          backdrop: const ImageBackdrop(_room),
          look: SceneLook(time: const LookId('pitchBlack')),
          onStage: const [
            Placement(role: _fox, at: StagePoint(0.45, 0.85)),
            Placement(role: _owl, at: StagePoint(0.8, 0.85)),
          ],
          timeline: [
            const WaitStep(Duration(seconds: 3)),
            StageEffectStep(const EffectId('light:torch'),
                target: _owl, settings: EffectSettings(const {})),
            const WaitStep(Duration(seconds: 8)),
          ],
        ),
      ],
    );

/// Images without bytes (placeholders) whose room has a lamp painted on the left.
class _LampImages implements TheaterImages {
  const _LampImages();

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
        PlateLight(const SpriteBox(0.08, 0.45, 0.14, 0.58), LightWords('lamp')),
      ];

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async => null;

  @override
  Future<List<String>> setting(DrawingRef drawing) async => const [];
}

const _child = RoleId('child');

/// Two scenes on [kitchen]'s cast and first stage: a morning that turns to night, then a night.
StoryScript _lightsShow(StoryScript kitchen) {
  final first = kitchen.scenes.first;
  Scene scene(String id, SceneLook look, List<TimelineStep> steps) => Scene(
        id: id,
        look: look,
        backdrop: first.backdrop,
        onStage: first.onStage,
        timeline: [...steps, const WaitStep(Duration(milliseconds: 800))],
      );
  return StoryScript(
    style: kitchen.style,
    cast: kitchen.cast,
    scenes: [
      scene('morning-to-night',
          SceneLook(time: const LookId('morning'), weather: LookIds.clear), [
        const WaitStep(Duration(seconds: 2)),
        // Eight seconds: CI's software-rendered emulators draw the graded stage at a few
        // frames a second, and the key's travel should still be seen in several frames.
        const StageEffectStep(EffectId('transition:day-to-night'),
            duration: Duration(seconds: 8)),
        const WaitStep(Duration(seconds: 9)),
      ]),
      scene('night', SceneLook(time: LookIds.night, weather: LookIds.clear), [
        const WaitStep(Duration(seconds: 1)),
      ]),
    ],
  );
}
