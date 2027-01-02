// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    hide ParticleSource, ParticleSpec, WashBlend, WashMotion, WashRegion;
import 'package:kritzel_theater/features/theater/effects/domain/star_sky.dart'
    show StarShine, starClearance;
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart';
import 'package:kritzel_theater/features/theater/stage/domain/theater_images.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/backdrop_component.dart';
import 'package:kritzel_theater/features/theater/lighting/presentation/figure_light_glow.dart';
import 'package:kritzel_theater/features/theater/lighting/domain/window_shaft.dart';
import 'package:kritzel_theater/features/theater/lighting/presentation/window_lights.dart'
    show WindowLights;
import 'package:kritzel_theater/features/theater/lighting/presentation/stage_lights.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/stage_readouts.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

import 'package:kritzel_theater/features/theater/looks/looks.dart'
    show DefinitionAxis;

import '../stage/scene_looks_test.dart' show catalog;
import '../stage/theater_game_test.dart' show advance, pngBytes;
import 'package:kritzel_theater/features/theater/effects/domain/light_rig.dart'
    show DarkLook, NightStrength;
import 'package:kritzel_theater/features/theater/weather/domain/material_looks.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/materials.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/lit_paper.dart';
import 'package:kritzel_theater/features/theater/particles/particles.dart'
    show LitKind, LitParticles;

/// The drawn lights on the stage (plan lights-and-toolkit, T3 and T4): light layers of a
/// stage set screen, their glows, the sky bodies by the time of day (the stage adds none of its
/// own since plan lights-quick-wins), the speaker's light and the lighting steps of format v5.

const fox = RoleId('fox');
const wizard = RoleId('wizard');
const screen = DrawingRef('screen');

/// Images with light words and drawing light sources.
class LightImages implements TheaterImages {
  LightImages(this.png,
      {this.words = const {},
      this.sources = const {},
      this.cloudsOf = const {},
      this.settings = const {}});

  final Uint8List png;

  /// How often each figure was asked for.
  final Map<String, int> asked = {};
  final Map<String, LightWords> words;
  final Map<DrawingRef, List<StageLightSource>> sources;
  final Map<DrawingRef, List<StageCloud>> cloudsOf;
  final Map<DrawingRef, List<String>> settings;

  @override
  Future<FigureImage?> figure(FigureRef figure) async {
    asked.update(figure.id, (n) => n + 1, ifAbsent: () => 1);
    return FigureImage(png, light: words[figure.id]);
  }

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async => png;

  @override
  Future<List<int>?> palette(DrawingRef drawing) async => null;

  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing) async =>
      cloudsOf[drawing] ?? const [];

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async =>
      sources[drawing] ?? const [];

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async => null;

  @override
  Future<List<String>> setting(DrawingRef drawing) async =>
      settings[drawing] ?? const [];
}

/// A stage set screen with a sun, a moon and a star cut as figures (layers), a lamp and an
/// optional window painted on its plate, and a rainbow.
final screenLights = <StageLightSource>[
  LayerLight(const FigureRef('sun'), LightWords('sun'),
      x: 0.85, y: 0.3, scale: 0.5),
  LayerLight(const FigureRef('moon'), LightWords('moon'),
      x: 0.15, y: 0.3, scale: 0.5),
  LayerLight(const FigureRef('star'), LightWords('star'),
      x: 0.5, y: 0.15, scale: 0.2),
  PlateLight(const SpriteBox(0.6, 0.5, 0.65, 0.6), LightWords('lamp')),
  PlateLight(const SpriteBox(0.3, 0.4, 0.38, 0.5),
      LightWords('window', glow: const ['optional'])),
  PlateLight(const SpriteBox(0.4, 0.05, 0.6, 0.25), LightWords('rainbow')),
];

Scene lightScene(String id, SceneLook look,
        {Backdrop backdrop = const ImageBackdrop(screen),
        List<TimelineStep> timeline = const []}) =>
    Scene(
      id: id,
      transition: const Cut(),
      backdrop: backdrop,
      look: look,
      onStage: const [
        Placement(role: fox, at: StagePoint(0.25, 0.85)),
        Placement(role: wizard, at: StagePoint(0.75, 0.85)),
      ],
      timeline: timeline,
    );

final castWithWand = [
  const CastMember(id: fox, name: 'Fox', figure: FigureRef('fig-fox')),
  const CastMember(id: wizard, name: 'Wand', figure: FigureRef('fig-wand')),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List png;
  setUpAll(() async => png = await pngBytes(40, 40));

  Future<TheaterGame> stage(List<Scene> scenes,
      {Map<String, LightWords> words = const {},
      List<StageLightSource>? sources,
      List<StageCloud> clouds = const [],
      List<String> setting = const [],
      StoryMood mood = StoryMood.cheerful,
      bool looks = true}) async {
    final game = await initializeGame(() {
      final game = TheaterGame(
        mood: mood,
        cast: castWithWand,
        scenes: scenes,
        images: LightImages(png, words: {
          'fig-wand': LightWords('magic', glow: const ['changing']),
          ...words,
        }, sources: {
          screen: sources ?? screenLights
        }, cloudsOf: {
          screen: clouds
        }, settings: {
          screen: setting
        }),
      );
      if (looks) game.useLooks(catalog, limits: AudienceLimits.asWritten);
      return game;
    });
    return game;
  }

  Future<void> play(TheaterGame game, int index, Scene scene) async {
    await game.beginScene(index, scene);
    await advance(game, const Duration(milliseconds: 1500));
  }

  ({double shown, bool glows}) source(TheaterGame game, String word,
          [int index = 0]) =>
      game.lights.sources
          .where((s) => s.light.kind == word)
          .map((s) => (shown: s.shown, glows: s.glows))
          .elementAt(index);

  group('lights by default (Decisions 4–6)', () {
    test('a sun by day, the moon and stars at night, both as drawn', () async {
      final scenes = [
        lightScene('day', SceneLook()),
        lightScene('night', SceneLook(time: LookIds.night)),
        lightScene('both',
            SceneLook(time: LookIds.night, skyBodies: SkyBodies.asDrawn)),
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      // The layers stand over the drawing, the sun shows and glows, the moon and star hide.
      expect(game.views.single.lightItems, hasLength(3));
      expect(source(game, 'sun'), (shown: 1.0, glows: true));
      expect(source(game, 'moon'), (shown: 0.0, glows: false));
      expect(source(game, 'star'), (shown: 0.0, glows: false));

      await play(game, 1, scenes[1]);
      expect(source(game, 'sun'), (shown: 0.0, glows: false));
      expect(source(game, 'moon'), (shown: 1.0, glows: true));
      expect(source(game, 'star'), (shown: 1.0, glows: true));

      await play(game, 2, scenes[2]);
      expect(source(game, 'sun').shown, 1);
      expect(source(game, 'moon').shown, 1);
    });

    test('a night step fades the sun out and the moon in', () async {
      final scenes = [lightScene('day', SceneLook())];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      game.effect(LookStep(time: LookIds.night)).ignore();
      await advance(game, const Duration(milliseconds: 300));
      final sun = source(game, 'sun').shown;
      expect(sun, inExclusiveRange(0, 1), reason: 'fading');
      await advance(game, const Duration(seconds: 4));
      expect(source(game, 'sun').shown, 0);
      expect(source(game, 'moon').shown, 1);
    });

    test(
        'a lamp and a window glow at night, a window the scan marked optional '
        'too; a glow step lights it by day', () async {
      final scenes = [
        lightScene('night', SceneLook(time: LookIds.night)),
        lightScene('noon', SceneLook(time: const LookId('noon'))),
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      expect(source(game, 'lamp').glows, isTrue);
      expect(source(game, 'window').glows, isTrue);
      // A lit window keeps a pool of light in the night grade.
      expect(game.grade.pools, isNotEmpty);
      // A step switches it off.
      await game.effect(GlowStep(const LightSourceTarget(LookId('window')),
          strength: LookStrength.off));
      game.update(0.1);
      expect(source(game, 'window').glows, isFalse);

      await play(game, 1, scenes[1]);
      expect(source(game, 'window').glows, isFalse);
      await game.effect(GlowStep(const LightSourceTarget(LookId('window'))));
      game.update(0.1);
      expect(source(game, 'window').glows, isTrue);
      await game.effect(const LightingEnd(kind: LightingKind.glow));
      game.update(0.1);
      expect(source(game, 'window').glows, isFalse);
    });

    test(
        'lightSources: off silences every default glow; a glow step still lights',
        () async {
      final scenes = [
        lightScene('off',
            SceneLook(time: LookIds.night, lightSources: LightSources.off))
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      expect(game.lights.sources.where((s) => s.glows), isEmpty);
      expect(game.figures[wizard]!.light.glowLayer.glow, isNull);
      await game.effect(GlowStep(const LightSourceTarget(LookId('lamp'))));
      await game.effect(const GlowStep(RoleTarget(fox),
          colour: LookId('blue'), strength: LookStrength.strong));
      await advance(game, const Duration(milliseconds: 900));
      expect(source(game, 'lamp').glows, isTrue);
      expect(game.figures[fox]!.light.glowLayer.glow?.magic, isNotNull);
      expect(game.figures[fox]!.light.glowLayer.level, 1);
    });

    test('a rainbow glows; a magic wand glows in changing colours', () async {
      final scenes = [lightScene('day', SceneLook())];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      expect(source(game, 'rainbow').glows, isTrue);
      final wand = game.figures[wizard]!.light.glowLayer;
      expect(wand.glow?.magic?.colours.length, greaterThan(1));
      final before = wand.colourNow;
      await advance(game, const Duration(seconds: 2));
      expect(wand.colourNow, isNot(before));
      expect(game.figures[fox]!.light.glowLayer.glow, isNull);
      // The glow sits behind the art, under the mouth layer (One-tap plan 6).
      final turn = wand.parent!;
      expect(turn.children.first, isA<FigureLightGlow>());
    });

    test('the boring mood glows small and centre-only', () async {
      final scenes = [
        // The mood's glow scale plays with the weather looks (plan scene-looks).
        lightScene(
            'plain', SceneLook(time: LookIds.night, weather: LookIds.clear)),
        lightScene(
            'boring',
            SceneLook(
                time: LookIds.night,
                weather: LookIds.clear,
                mood: const LookId('boring'))),
      ];
      final game = await stage(scenes);
      GlowLook lamp() => game.lights.sourceGlows
          .whereType<LightGlow>()
          .firstWhere((g) => g.look.kind == LightSourceKind.lamp)
          .look;
      await play(game, 0, scenes[0]);
      final plain = lamp();
      await play(game, 1, scenes[1]);
      final boring = lamp();
      expect(boring.reach, lessThan(plain.reach * 0.6));
      expect(boring.core, greaterThanOrEqualTo(plain.core));
    });

    test(
        'the stage adds no sun, moon or stars when none is drawn, by day or night '
        '(plan lights-quick-wins)', () async {
      final scenes = [
        lightScene('day', SceneLook()),
        lightScene('sunset', SceneLook(time: const LookId('sunset'))),
        lightScene('night', SceneLook(time: LookIds.night)),
        lightScene('moonlit', SceneLook(time: const LookId('moonlitNight'))),
      ];
      final game = await stage(scenes, sources: const []);
      for (final (i, scene) in scenes.indexed) {
        await play(game, i, scene);
        expect(game.lights.descendants().whereType<LightGlow>(), isEmpty,
            reason: scene.id);
        expect(game.lights.descendants().whereType<MagicGlow>(), isEmpty,
            reason: scene.id);
        expect(game.lights.sourceGlows, isEmpty, reason: scene.id);
      }
      // No moon's pool either: only the glowing wand (a cast figure with a light word) keeps
      // its light at night.
      final wand = game.figures[wizard]!.stageBounds.center;
      expect(game.grade.pools.every((p) => (p.at - wand).distance < 1), isTrue);
    });

    test('a drawn sun glows less in snow (K15)', () async {
      final scenes = [
        lightScene('clear', SceneLook(weather: LookIds.clear)),
        lightScene('snow', SceneLook(weather: LookIds.snowy)),
      ];
      final game = await stage(scenes);
      double sun() => game.lights.sourceGlows
          .whereType<LightGlow>()
          .firstWhere((g) => g.look.kind == LightSourceKind.sun)
          .look
          .strength;
      await play(game, 0, scenes[0]);
      final clear = sun();
      await play(game, 1, scenes[1]);
      expect(sun(), lessThan(clear * 0.5));
    });

    test(
        'with the empty catalog (no definitions) the lights glow by their kind '
        'and every layer shows', () async {
      // One stage mode (review F6): the empty catalog has no time of day, so the night
      // plays the neutral time, where every sky body shows; the glows take the fallbacks.
      final scenes = [lightScene('night', SceneLook(time: LookIds.night))];
      final game = await stage(scenes, looks: false);
      await play(game, 0, scenes[0]);
      expect(game.lookState.defined, isFalse);
      for (final word in ['sun', 'moon', 'star', 'lamp', 'rainbow']) {
        expect(source(game, word), (shown: 1.0, glows: true), reason: word);
      }
      // An optional light still glows only when the story says so.
      expect(source(game, 'window').glows, isFalse);
    });

    test('the speaker\'s light darkens light sources outside it (Decision 8)',
        () async {
      final scenes = [lightScene('night', SceneLook(time: LookIds.night))];
      final game = await stage(scenes);
      game.cueStyle = SpeakerCueStyle.spotlight;
      await play(game, 0, scenes[0]);
      double lamp() => game.lights.sourceGlows
          .whereType<LightGlow>()
          .firstWhere((g) => g.look.kind == LightSourceKind.lamp)
          .look
          .strength;
      final before = lamp();
      game.showCaption(
          const Caption(speakerName: 'Fox', text: 'Hi', role: fox));
      await advance(game, const Duration(milliseconds: 600));
      expect(game.grade.shadeDarkness, greaterThan(0.4));
      expect(lamp(), lessThan(before));
      game.clearCaption();
      await advance(game, const Duration(milliseconds: 600));
      expect(lamp(), closeTo(before, 1e-9));
    });

    // The time's light is a spot on its role (plan light-sources-and-shapes): 0.2 × 0.34 of
    // the stage height, inner 0.55, strength 0.85, in the key's colour.
    bool poolOn(TheaterGame game, RoleId role) => game.grade.lights.any((p) =>
        (p.x * StageGeometry.width - game.figures[role]!.stageBounds.center.dx)
                .abs() <
            1 &&
        p.rx == StageLights.spotRx &&
        p.ry == StageLights.spotRy &&
        p.inner == StageLights.spotInner &&
        p.strength == StageLights.spotStrength &&
        p.colour == game.grade.shownRig.key.colour);

    test(
        'the time\'s light is a spot on its lightOn role, following it, and no beam '
        '(plan lights-quick-wins, Decision 2)', () async {
      final scenes = [
        lightScene(
            'sunrise', SceneLook(time: const LookId('sunrise'), lightOn: fox)),
        lightScene('sunset', SceneLook(time: const LookId('sunset'))),
        lightScene('moonlit',
            SceneLook(time: const LookId('moonlitNight'), lightOn: fox)),
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      expect(game.descendants().whereType<DirectedLight>(), isEmpty);
      expect(game.lights.timeLightOn, fox);
      expect(poolOn(game, fox), isTrue);
      // The pool follows the role.
      game.figures[fox]!.position.x += 200;
      game.update(0.016);
      expect(poolOn(game, fox), isTrue);

      // A sunset that names no role: no pool from the time, no beam.
      await play(game, 1, scenes[1]);
      expect(game.descendants().whereType<DirectedLight>(), isEmpty);
      expect(game.lights.timeLightOn, isNull);
      expect(poolOn(game, fox), isFalse);

      await play(game, 2, scenes[2]);
      expect(game.descendants().whereType<DirectedLight>(), isEmpty);
      expect(game.lights.timeLightOn, fox);
      expect(poolOn(game, fox), isTrue);
    });

    test('a moonlit night\'s pool needs no moon on stage', () async {
      final scenes = [
        lightScene('moonlit',
            SceneLook(time: const LookId('moonlitNight'), lightOn: fox)),
      ];
      final game = await stage(scenes, sources: const []);
      await play(game, 0, scenes[0]);
      expect(game.lights.timeLightOn, fox);
      expect(poolOn(game, fox), isTrue);
      // The moon is the key: it casts from its arc without a drawn moon (plan light-rig).
      final key = game.lights
          .castLights()
          .singleWhere((l) => l.kind == CastLightKind.key);
      expect(key.arc, 40);
      expect(key.x, isNaN);
    });

    test(
        'the key of a sunrise, a sunset and a moonlit night casts, from a drawn body when shown',
        () async {
      final scenes = [
        lightScene('sunrise', SceneLook(time: const LookId('sunrise'))),
        lightScene('sunset', SceneLook(time: const LookId('sunset'))),
        lightScene('moonlit', SceneLook(time: const LookId('moonlitNight'))),
      ];
      for (final drawn in [true, false]) {
        final game = await stage(scenes, sources: drawn ? null : const []);
        for (final (i, scene) in scenes.take(2).indexed) {
          await play(game, i, scene);
          expect(
              game.lights
                  .castLights()
                  .where((l) => l.kind == CastLightKind.key),
              hasLength(1),
              reason: '${scene.id}, drawn $drawn');
        }
        await play(game, 2, scenes[2]);
        final moon = game.lights
            .castLights()
            .singleWhere((l) => l.kind == CastLightKind.key);
        expect(moon.x.isNaN, !drawn, reason: 'moonlit, drawn $drawn');
      }
    });
  });

  group('review fixes', () {
    test('a layer figure that is also a role is read once', () async {
      final scenes = [lightScene('day', SceneLook())];
      late LightImages images;
      final game = await initializeGame(() {
        images = LightImages(png, words: {
          'fig-wand': LightWords('magic', glow: const ['changing']),
        }, sources: {
          screen: [
            LayerLight(const FigureRef('fig-fox'), LightWords('sun'),
                x: 0.85, y: 0.3, scale: 0.5),
          ],
        });
        return TheaterGame(cast: castWithWand, scenes: scenes, images: images)
          ..useLooks(catalog, limits: AudienceLimits.asWritten);
      });
      await play(game, 0, scenes[0]);
      expect(images.asked['fig-fox'], 1);
    });

    test('a mask glow holds its own handle on the layer\'s image', () async {
      final scenes = [lightScene('day', SceneLook())];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      final view = game.descendants().whereType<BackdropComponent>().first;
      final sun = view.lightItems
          .firstWhere((l) => l.light.light.kind == 'sun')
          .item
          .sprite!
          .image;
      final glow = game.lights.sourceGlows
          .whereType<LightGlow>()
          .firstWhere((g) => g.mask != null && g.mask!.isCloneOf(sun));
      expect(identical(glow.mask, sun), isFalse);
      expect(glow.ownsMask, isTrue);
    });

    test('the moonlight casts from the drawn moon after a pan', () async {
      final scenes = [
        lightScene('day', SceneLook()),
        Scene(
          id: 'moonlit',
          transition: const Pan(duration: Duration(seconds: 1)),
          backdrop: const ImageBackdrop(screen),
          look: SceneLook(time: const LookId('moonlitNight'), lightOn: fox),
          onStage: const [
            Placement(role: fox, at: StagePoint(0.25, 0.85)),
            Placement(role: wizard, at: StagePoint(0.75, 0.85)),
          ],
        ),
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      final panned = game.beginScene(1, scenes[1]);
      await advance(game, const Duration(seconds: 3));
      await panned;
      final moon = game.lights
          .castLights()
          .singleWhere((l) => l.kind == CastLightKind.key);
      // The moon layer stands at 0.15 × the stage's width, 0.3 × its height.
      expect(moon.x, inInclusiveRange(0, 0.4 * 1600));
      expect(moon.y, inInclusiveRange(0, 0.6 * 900));
    });

    test('steps aim at a scenery figure without a light word', () async {
      const tree = FigureRef('tree');
      final scenes = [
        lightScene('day', SceneLook(),
            backdrop: CanvasBackdrop(items: const [
              BackdropItem(figure: tree, at: StagePoint(0.5, 0.8)),
            ])),
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      await advance(game, const Duration(milliseconds: 500));
      final before = game.lights.sourceGlows.length;
      expect(game.lights.boundsOf(const FigureTarget(tree)), isNotNull);
      await game.effect(const GlowStep(FigureTarget(tree)));
      game.update(0.1);
      expect(game.lights.sourceGlows.length, before + 1);
      await game.effect(const LightingEnd(kind: LightingKind.glow));
      game.update(0.1);
      expect(game.lights.sourceGlows.length, before,
          reason: 'it glows only while a step lights it');
      expect(game.lights.sources.map((s) => s.light.kind),
          isNot(contains('magic')));
    });
  });

  group('the lighting steps (Decision 7)', () {
    test(
        'a glow step or a lighting end keeps the time\'s light shining (review)',
        () async {
      final scenes = [
        lightScene(
            'sunset', SceneLook(time: const LookId('sunset'), lightOn: fox)),
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      bool lit() => game.lights.litNames.contains('lightOn');
      expect(lit(), isTrue);
      await game.effect(GlowStep(const LightSourceTarget(LookId('lamp'))));
      await game.effect(const LightingEnd(kind: LightingKind.glow));
      await advance(game, const Duration(milliseconds: 300));
      expect(game.lights.timeLightOn, fox);
      expect(lit(), isTrue);
    });

    test(
        'a lighting end on a target ends the wash and particles there (review)',
        () async {
      final scenes = [lightScene('day', SceneLook())];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      await game.effect(WashStep(
          WashSpec(region: WashRegion.target, target: const RoleTarget(fox))));
      await game.effect(ParticlesStep(ParticlesKind.custom,
          from: const RoleTarget(fox),
          spec: ParticleSpec(duration: const Duration(seconds: 10))));
      await game.effect(ParticlesStep(ParticlesKind.custom,
          from: const RoleTarget(wizard),
          spec: ParticleSpec(duration: const Duration(seconds: 10))));
      game.update(0.1);
      // Another target ends nothing.
      await game.effect(const LightingEnd(target: RoleTarget(wizard)));
      expect(game.lightingSteps.wash, isNotNull);
      expect(game.lightingSteps.particles, hasLength(1));
      await game.effect(const LightingEnd(target: RoleTarget(fox)));
      expect(game.lightingSteps.wash, isNull);
      expect(game.lightingSteps.particles, isEmpty);
    });

    test('a focus spotlight darkens around its target for one line', () async {
      final scenes = [lightScene('day', SceneLook())];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      await game.effect(
          const FocusStep(RoleTarget(wizard), hint: FocusKind.spotlight));
      await advance(game, const Duration(milliseconds: 600));
      expect(game.lightingSteps.focus?.hint, FocusHint.spotlight);
      final shade = game.grade.shadeTarget!;
      expect(shade.contains(game.figures[wizard]!.stageBounds.center), isTrue);
      expect(shade.contains(game.figures[fox]!.stageBounds.center), isFalse);
      // The line it is for: the focus wins over the speaker's light, then ends with the line.
      game.showCaption(
          const Caption(speakerName: 'Fox', text: 'Look!', role: fox));
      game.update(0.1);
      expect(game.grade.shadeTarget, shade);
      game.clearCaption();
      game.update(0.1);
      expect(game.lightingSteps.focus, isNull);
      await advance(game, const Duration(milliseconds: 600));
      expect(game.grade.shadeDarkness, 0);
    });

    test('the other focus hints mark their target', () async {
      final scenes = [lightScene('day', SceneLook())];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      for (final hint in [
        FocusKind.glow,
        FocusKind.shimmer,
        FocusKind.pointer
      ]) {
        await game.effect(FocusStep(const RoleTarget(fox), hint: hint));
        await advance(game, const Duration(milliseconds: 300));
        expect(game.lightingSteps.focus?.hint.name, hint.name);
        expect(
            game.lightingSteps.focus!.target, game.figures[fox]!.stageBounds);
      }
      await game.effect(const LightingEnd(kind: LightingKind.focus));
      expect(game.lightingSteps.focus, isNull);
    });

    test(
        'a directed light lands on its target with a pool, ends on LightingEnd',
        () async {
      final scenes = [lightScene('night', SceneLook(time: LookIds.night))];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      await game.effect(LightStep(
          const LightSourceTarget(LookId('moon')), const RoleTarget(fox),
          colour: const LookId('silver')));
      await advance(game, const Duration(milliseconds: 300));
      final light = game.lightingSteps.light!;
      expect(light.target, game.figures[fox]!.stageBounds);
      expect(game.grade.pools.first.at.dx,
          closeTo(game.figures[fox]!.stageBounds.center.dx, 1));
      await game.effect(const LightingEnd(kind: LightingKind.light));
      expect(game.lightingSteps.light, isNull);
    });

    test(
        'a writer\'s beam still mounts a directed light '
        '(plan lights-quick-wins: only the time\'s beam went)', () async {
      final scenes = [lightScene('night', SceneLook(time: LookIds.night))];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      await game.effect(LightStep(
          const LightSourceTarget(LookId('lamp')), const RoleTarget(fox),
          colour: const LookId('silver')));
      await advance(game, const Duration(milliseconds: 300));
      expect(game.descendants().whereType<DirectedLight>(), hasLength(1));
      game.render(ui.Canvas(ui.PictureRecorder()));
    });

    LitPaper thrown(TheaterGame game) => game.lightingSteps.particles
        .whereType<MaterialField>()
        .single
        .fields
        .single as LitPaper;

    test('the built-in impact plays in the story\'s mood', () async {
      for (final (mood, pace) in [
        (StoryMood.calm, 0.7),
        (StoryMood.exciting, 1.4),
      ]) {
        final scenes = [lightScene('day', SceneLook())];
        final game = await stage(scenes, mood: mood);
        await play(game, 0, scenes[0]);
        await game.effect(
            const ParticlesStep(ParticlesKind.impact, from: RoleTarget(fox)));
        await advance(game, const Duration(milliseconds: 20));
        expect(thrown(game).pace, pace);
      }
    });

    test(
        'an impact throws lit paper; a burst\'s light lasts a moment; a custom '
        'spark is light (plans weather-renderers and effect-looks)', () async {
      final scenes = [lightScene('day', SceneLook())];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      await game.effect(
          const ParticlesStep(ParticlesKind.impact, from: RoleTarget(fox)));
      await advance(game, const Duration(milliseconds: 100));
      expect(builtInImpact, EffectMaterial.paper);
      expect(thrown(game).alive, greaterThan(10));
      expect(game.lightingSteps.effectPracticals, isEmpty);
      game.lightingSteps.burstLight(const ui.Offset(800, 400));
      await advance(game, const Duration(milliseconds: 50));
      expect(
          game.lightingSteps.effectPracticals
              .where((p) => p.name.startsWith('burst#')),
          hasLength(1));
      await advance(game, const Duration(milliseconds: 500));
      expect(
          game.lightingSteps.effectPracticals
              .where((p) => p.name.startsWith('burst#')),
          isEmpty,
          reason: 'the burst\'s light lasts 0.4 s');
      await game.effect(ParticlesStep(ParticlesKind.custom,
          from: const RoleTarget(fox),
          spec: ParticleSpec(shape: ParticleShape.spark, rate: 30)));
      await advance(game, const Duration(milliseconds: 200));
      expect(
          game.lightingSteps.particles
              .whereType<LitParticles>()
              .where((f) => f.recipe.kind == LitKind.sparks),
          hasLength(1));
      await advance(game, const Duration(seconds: 3));
      game.render(ui.Canvas(ui.PictureRecorder()));
    });

    test(
        'built-in particles and custom ones with a figure\'s sprite stay in budget',
        () async {
      final scenes = [
        lightScene('day', SceneLook(), timeline: [
          ParticlesStep(ParticlesKind.custom,
              from: const RoleTarget(wizard),
              spec: ParticleSpec(
                  shape: ParticleShape.sprite,
                  sprite: const FigureRef('sun'),
                  rate: 60,
                  lifetime: 10,
                  duration: const Duration(seconds: 10))),
        ]),
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      await game.effect(ParticlesStep(ParticlesKind.magic,
          from: const RoleTarget(wizard), to: const RoleTarget(fox)));
      await game.effect(
          const ParticlesStep(ParticlesKind.impact, from: RoleTarget(fox)));
      await game.effect(
          const ParticlesStep(ParticlesKind.smoke, from: RoleTarget(fox)));
      for (var i = 0; i < 3; i++) {
        await game.effect(scenes[0].timeline.single);
      }
      final custom = game.lightingSteps.particles
          .whereType<LitPaper>()
          .where((p) => p.colours.first == 0xFFFFFFFF);
      expect(custom, hasLength(3));
      for (var i = 0; i < 30; i++) {
        await advance(game, const Duration(milliseconds: 200));
        expect(game.effects.budget.used,
            lessThanOrEqualTo(game.effects.budget.total));
      }
      expect(game.effects.budget.used, greaterThan(100));
      await game.effect(const LightingEnd(kind: LightingKind.particles));
      await advance(game, const Duration(seconds: 11));
      expect(game.effects.budget.used, 0);
    });

    test('a colour wash over the sky plays and ends on LightingEnd', () async {
      final scenes = [lightScene('day', SceneLook())];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      await game
          .effect(WashStep(WashSpec(region: WashRegion.sky), strength: 0.3));
      game.update(0.1);
      final wash = game.lightingSteps.wash!;
      expect(wash.spec.strength, 0.3);
      expect(wash.spec.region.name, 'sky');
      await game.effect(const LightingEnd(kind: LightingKind.wash));
      expect(game.lightingSteps.wash, isNull);
      // A scene's end takes every lighting step's look with it.
      await game.effect(WashStep(WashSpec(), strength: 0.2));
      await game.effect(GlowStep(const LightSourceTarget(LookId('window'))));
      await play(game, 0, scenes[0]);
      expect(game.lightingSteps.wash, isNull);
      expect(source(game, 'window').glows, isFalse);
    });

    test('reduced motion plays the still versions', () async {
      final scenes = [lightScene('night', SceneLook(time: LookIds.night))];
      final game = await stage(scenes);
      game.reduceMotion = true;
      await play(game, 0, scenes[0]);
      await game.effect(WashStep(
          WashSpec(motion: WashMotion.drift, region: WashRegion.ground)));
      await game
          .effect(const FocusStep(RoleTarget(fox), hint: FocusKind.pointer));
      game.update(0.1);
      expect(game.lightingSteps.wash!.reduceMotion, isTrue);
      expect(game.lightingSteps.focus!.reduceMotion, isTrue);
      final wand = game.figures[wizard]!.light.glowLayer;
      final colour = wand.colourNow;
      await advance(game, const Duration(seconds: 2));
      expect(wand.colourNow, colour);
      // Every step renders.
      final recorder = ui.PictureRecorder();
      game.render(ui.Canvas(recorder));
      recorder.endRecording().dispose();
    });
  });

  group('effects round 2 (plan effects-round-2, T9)', () {
    test(
        'a dark room hides the sky and its bodies; a drawn lamp glows with a lit pool',
        () async {
      final scenes = [
        lightScene('room', SceneLook(time: const LookId('darkRoom')))
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      expect(game.stageLook.timeId, 'darkRoom');
      expect(game.grade.darkness, greaterThan(0.5));
      expect(source(game, 'sun').shown, 0);
      expect(source(game, 'moon').shown, 0);
      expect(source(game, 'star').shown, 0);
      expect(source(game, 'lamp').glows, isTrue);
      expect(game.grade.pools, isNotEmpty);
    });

    test('a light effect never darkens: the grade stays as without it',
        () async {
      for (final time in [
        LookIds.day,
        LookIds.night,
        const LookId('darkRoom')
      ]) {
        final scenes = [lightScene('a', SceneLook(time: time))];
        final game = await stage(scenes);
        await play(game, 0, scenes[0]);
        final darkness = game.grade.darkness, level = game.grade.air.level;
        for (final id in [
          'light',
          'light:candle',
          'light:lamp:cold',
          'light:moon',
          'light:fire',
          'light:magic'
        ]) {
          game.effect(StageEffectStep(EffectId(id),
              source: id == 'light:lamp:cold'
                  ? const LightSourceTarget(LookId('lamp'))
                  : null,
              settings: EffectSettings(
                  {'flicker': 'stutter', 'edge': 'hard', 'tint': 'red'})));
          await advance(game, const Duration(milliseconds: 100));
          expect(game.grade.darkness, darkness, reason: '$time $id');
          expect(game.grade.air.level, level, reason: '$time $id');
          for (final wash in game.lightingSteps.effectWashes.values) {
            expect(wash.spec.blend.name, 'glow', reason: '$time $id');
          }
        }
      }
    });

    test(
        'a pool in the dark room lies under its lamp; a beam is a spot on its target, '
        'drawn only with beam: visible (plan light-sources-and-shapes)',
        () async {
      final scenes = [
        lightScene('room', SceneLook(time: const LookId('darkRoom')))
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      game.effect(StageEffectStep(const EffectId('light:lamp'),
          source: const LightSourceTarget(LookId('lamp')),
          settings: EffectSettings(const {'shape': 'pool', 'tint': 'red'})));
      await advance(game, const Duration(milliseconds: 100));
      final lamp =
          game.lights.boundsOf(const LightSourceTarget(LookId('lamp')))!;
      final pool = game.lightingSteps.effectPracticals.single.practical;
      expect(pool.x * StageGeometry.width, closeTo(lamp.center.dx, 1));
      expect(pool.y * StageGeometry.height, greaterThan(lamp.center.dy));
      expect(pool.rx, greaterThan(pool.ry));
      expect(game.grade.lights, contains(pool));
      game.effect(StageEffectStep(const EffectId('light:torch'),
          source: const LightSourceTarget(LookId('lamp')),
          target: fox,
          settings: EffectSettings(const {})));
      await advance(game, const Duration(milliseconds: 100));
      final spot = game.lightingSteps.effectPracticals.single.practical;
      expect(spot.x * StageGeometry.width,
          closeTo(game.figures[fox]!.stageBounds.center.dx, 1));
      expect(spot.rx, 0.17);
      expect(spot.ry, 0.26);
      expect(spot.inner, 0.5);
      expect(spot.colour, 0xFFFFF9F2);
      expect(game.lightingSteps.effectBeams, isEmpty);
      expect(game.descendants().whereType<DirectedLight>(), isEmpty);
      game.effect(StageEffectStep(const EffectId('light:lamp'),
          source: const LightSourceTarget(LookId('lamp')),
          target: fox,
          settings: EffectSettings(
              const {'shape': 'beam', 'flicker': 'soft', 'beam': 'visible'})));
      await advance(game, const Duration(milliseconds: 100));
      final beam = game.lightingSteps.effectBeams.values.single;
      expect(beam.flicker, LightFlicker.soft);
      expect(game.lightingSteps.effectWashes, isEmpty);
    });

    test(
        'by day a step\'s pool takes no practical\'s place at a budget of one '
        '(code review)', () async {
      final scenes = [lightScene('day', SceneLook(time: const LookId('noon')))];
      final game = await stage(scenes);
      game.lights.maxPracticals = 1;
      await play(game, 0, scenes[0]);
      // A role lit by a magic glow keeps a big pool (strength 0.8).
      await game.effect(const GlowStep(RoleTarget(fox),
          colour: LookId('blue'), strength: LookStrength.strong));
      // A faint, small candle: weaker than the pool would be at night.
      game.effect(StageEffectStep(const EffectId('light:candle'),
          at: const StagePoint(0.5, 0.5),
          strength: 0,
          settings: EffectSettings(const {'radius': 0.1})));
      await advance(game, const Duration(milliseconds: 100));
      expect(game.grade.poolLevel, lessThan(0.001));
      expect(game.lights.litNames, hasLength(1));
      expect(game.lights.litNames.where((n) => n.startsWith('pool:')), isEmpty);
      expect(game.grade.pools, isEmpty);
      expect(game.grade.practicalBudget, 1);
    });

    test('a patch lies on the floor beside its window, wider than high',
        () async {
      final scenes = [
        lightScene('room', SceneLook(time: const LookId('darkRoom')))
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      game.effect(StageEffectStep(EffectIds.light,
          source: const LightSourceTarget(LookId('lamp')),
          settings: EffectSettings(const {'shape': 'patch'})));
      await advance(game, const Duration(milliseconds: 100));
      final patch = game.lightingSteps.effectPracticals.single.practical;
      expect(patch.inner, 0.8);
      expect(patch.rx, 0.22);
      expect(patch.ry, closeTo(0.09, 1e-9));
    });

    test('a light step\'s flicker and edge reach its directed light', () async {
      final scenes = [lightScene('night', SceneLook(time: LookIds.night))];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      await game.effect(const LightStep(
          LightSourceTarget(LookId('lamp')), RoleTarget(fox),
          flicker: LookId('stutter'), edge: LookId('hard')));
      game.update(0.1);
      final light = game.lightingSteps.light!;
      expect(light.flicker, LightFlicker.stutter);
      expect(light.hardEdge, isTrue);
    });
  });

  group('the key from a drawn sun or moon (plan light-sources-and-shapes, T3)',
      () {
    LayerLight sun(double x, double y, double scale, [String id = 'sun']) =>
        LayerLight(FigureRef(id), LightWords('sun'), x: x, y: y, scale: scale);

    test('a sun drawn top right at morning lights from the right', () async {
      final scenes = [
        lightScene('morning', SceneLook(time: const LookId('morning')))
      ];
      final game = await stage(scenes, sources: [sun(0.85, 0.2, 0.4)]);
      await play(game, 0, scenes[0]);
      expect(game.grade.drawnArc, greaterThan(100));
      expect(game.grade.shownRig.key.arc, game.grade.drawnArc);
      final key = game.lights
          .castLights()
          .singleWhere((l) => l.kind == CastLightKind.key);
      expect(key.arc, game.grade.drawnArc);
    });

    test('of two drawn suns the larger decides; the probe names both',
        () async {
      final scenes = [lightScene('day', SceneLook(time: const LookId('day')))];
      final game = await stage(scenes,
          sources: [sun(0.15, 0.2, 0.15, 'small'), sun(0.85, 0.2, 0.5)]);
      await play(game, 0, scenes[0]);
      expect(game.lights.suns, hasLength(2));
      expect(game.grade.drawnArc, greaterThan(100));
    });

    test(
        'light:sun turns the key and mounts no sun, with a drawn sun and '
        'without one', () async {
      for (final sources in [
        [sun(0.85, 0.2, 0.4)],
        <StageLightSource>[],
      ]) {
        final scenes = [
          lightScene('day', SceneLook(time: const LookId('day')))
        ];
        final game = await stage(scenes, sources: sources);
        await play(game, 0, scenes[0]);
        final before = game.descendants().length;
        game.effect(StageEffectStep(const EffectId('light:sun'),
            settings: EffectSettings(const {})));
        await advance(game, const Duration(milliseconds: 100));
        expect(game.lights.suns, hasLength(sources.length));
        expect(game.lightingSteps.effectKeys, hasLength(1));
        expect(game.descendants().whereType<LightGlow>().length,
            lessThanOrEqualTo(sources.length + 1));
        expect(game.descendants().whereType<DirectedLight>(), isEmpty);
        expect(game.descendants().length, lessThanOrEqualTo(before + 1));
      }
    });

    test(
        'day-to-night moves the sun layer along the arc; the next scene puts it '
        'back', () async {
      final scenes = [
        lightScene('day', SceneLook(time: const LookId('day'))),
        lightScene('day2', SceneLook(time: const LookId('day'))),
      ];
      final game = await stage(scenes, sources: [sun(0.5, 0.2, 0.3)]);
      await play(game, 0, scenes[0]);
      final home = game.lights.suns.single.box.center;
      game.effect(StageEffectStep(const EffectId('transition:day-to-night'),
          settings: EffectSettings(const {'seconds': 6})));
      var moved = 0.0;
      for (var i = 0; i < 20; i++) {
        game.update(0.2);
        for (final s in game.lights.suns) {
          moved = math.max(moved, (s.box.center - home).distance);
        }
      }
      expect(moved, greaterThan(50));
      await play(game, 1, scenes[1]);
      expect(game.lights.suns.single.box.center.dx, closeTo(home.dx, 1));
      expect(game.lights.suns.single.box.center.dy, closeTo(home.dy, 1));
    });

    test('a drawn rainbow is reported, and lights nothing', () async {
      final scenes = [
        lightScene('night', SceneLook(time: const LookId('night')))
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      expect(game.lights.drawnRainbow, isNotNull);
      expect(game.lights.litNames.where((n) => n.contains('rainbow')), isEmpty);
    });

    test(
        'a drawn rainbow whose glow is off is not reported (a bow of light plays '
        'instead; code review)', () async {
      final scenes = [
        lightScene(
            'night',
            SceneLook(
                time: const LookId('night'), lightSources: LightSources.off))
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      expect(game.lights.drawnRainbow, isNull);
    });
  });

  group('a drawn moon lights a plain night (owner, 2027-01-02)', () {
    LayerLight moon(double x, double y, double scale) =>
        LayerLight(const FigureRef('moon'), LightWords('moon'),
            x: x, y: y, scale: scale);
    Scene at(String time,
            {LightSources lights = LightSources.auto, RoleId? lightOn}) =>
        lightScene(
            time,
            SceneLook(
                time: LookId(time), lightSources: lights, lightOn: lightOn));
    Iterable<CastLight> keys(TheaterGame game) =>
        game.lights.castLights().where((l) => l.kind == CastLightKind.key);

    test('it is the key from its place and casts the figures\' shadows',
        () async {
      for (final (x, fromLeft) in [(0.15, true), (0.85, false)]) {
        // Without the wand, whose glow would be the stronger light.
        final scenes = [
          Scene(
            id: 'night',
            transition: const Cut(),
            backdrop: const ImageBackdrop(screen),
            look: SceneLook(time: LookIds.night, lightOn: fox),
            onStage: const [Placement(role: fox, at: StagePoint(0.25, 0.85))],
          )
        ];
        final game = await stage(scenes, sources: [moon(x, 0.2, 0.3)]);
        await play(game, 0, scenes[0]);
        final key = game.grade.shownRig.key;
        expect(key.moon, isTrue);
        expect(key.strength, inInclusiveRange(0.14, 0.18));
        expect(key.arc, fromLeft ? lessThan(80) : greaterThan(100));
        expect(game.grade.shownRig.glowAt, isNotNull);
        // The moon is one light: no lamp of its own beside the key.
        expect(game.lights.castLights(), hasLength(1));
        // The shadow lies away from it, fainter than a moonlit night's.
        final shadow = game.shadows.shadows.singleWhere((s) => s.role == fox);
        expect(shadow.light!.kind, CastLightKind.key);
        expect(shadow.shadow.mild, isFalse);
        expect(
            shadow.shadow.shear, fromLeft ? greaterThan(0.8) : lessThan(-0.8));
        expect(shadow.light!.gentle, 1);
        expect(shadow.shadow.alpha, lessThan(0.15 + 0.3 * 0.34));
        // Gentle light, no spot on the scene's role.
        expect(game.lights.timeLightOn, isNull);
      }
    });

    test('painted on the picture, a canvas layer or a cast figure all count',
        () async {
      final scenes = [at('night')];
      final plate = await stage(scenes, sources: [
        PlateLight(const SpriteBox(0.1, 0.1, 0.2, 0.25), LightWords('moon'))
      ]);
      await play(plate, 0, scenes[0]);
      expect(plate.grade.shownRig.key.moon, isTrue);
      final cast = await stage(scenes,
          sources: const [], words: {'fig-wand': LightWords('moon')});
      await play(cast, 0, scenes[0]);
      expect(cast.grade.shownRig.key.moon, isTrue);
      expect(cast.grade.shownRig.key.arc, greaterThan(90));
      final canvas = [
        lightScene('canvas', SceneLook(time: LookIds.night),
            backdrop: CanvasBackdrop(items: const [
              BackdropItem(figure: FigureRef('moon'), at: StagePoint(0.2, 0.3)),
            ]))
      ];
      final drawn = await stage(canvas,
          sources: const [], words: {'moon': LightWords('moon')});
      await play(drawn, 0, canvas[0]);
      expect(drawn.grade.shownRig.key.moon, isTrue);
    });

    test('by day, in pitch black, in a dark room and with the lights off none',
        () async {
      final scenes = [
        at('day'),
        at('noon'),
        at('blueHour'),
        at('darkRoom'),
        at('pitchBlack'),
        at('night', lights: LightSources.off),
      ];
      final game = await stage(scenes, sources: [moon(0.15, 0.2, 0.3)]);
      for (final (i, scene) in scenes.indexed) {
        await play(game, i, scene);
        await advance(game, const Duration(seconds: 2));
        expect(game.grade.shownRig.key.moon, isFalse, reason: scene.id);
        expect(game.grade.litByDrawnMoon, isFalse, reason: scene.id);
      }
      // Nor a night without one.
      final bare = await stage([at('night')], sources: const []);
      await play(bare, 0, at('night'));
      expect(keys(bare), isEmpty);
    });

    test('a moonlit night keeps its own, stronger moon', () async {
      final scenes = [at('moonlitNight')];
      final game = await stage(scenes, sources: [moon(0.15, 0.2, 0.3)]);
      await play(game, 0, scenes[0]);
      expect(game.grade.shownRig.key.strength, greaterThan(0.3));
      expect(game.grade.litByDrawnMoon, isFalse);
    });

    test('a moon that hides takes its light and its shadow with it softly',
        () async {
      final scenes = [at('night')];
      final game = await stage(scenes, sources: [moon(0.15, 0.2, 0.3)]);
      await play(game, 0, scenes[0]);
      expect(keys(game).single.shown, 1);
      game.lights.claimSky('sun', SkyClaim.sunshine);
      var light = game.grade.shownRig.key.strength;
      final faded = <double>[];
      for (var i = 0; i < 40; i++) {
        game.update(0.05);
        final now = game.grade.shownRig.key.strength;
        expect(now, lessThanOrEqualTo(light + 1e-9));
        expect(light - now, lessThan(0.02));
        light = now;
        faded.addAll(keys(game).map((l) => l.shown));
      }
      expect(light, 0);
      expect(faded.where((s) => s > 0.1 && s < 0.9), isNotEmpty);
    });

    test('it never casts as a lamp too: not as it comes, nor behind clouds',
        () async {
      final scenes = [
        at('night'),
        lightScene('cloudy',
            SceneLook(time: LookIds.night, weather: const LookId('cloudy'))),
      ];
      final game = await stage(scenes, sources: [moon(0.15, 0.2, 0.3)]);
      bool lamp() => game.lights.castLights().any((l) => l.owner == 'moon');
      await play(game, 0, scenes[0]);
      game.lights.claimSky('sun', SkyClaim.sunshine);
      await advance(game, const Duration(seconds: 2));
      game.lights.endSkyClaim('sun');
      for (var i = 0; i < 30; i++) {
        game.update(0.05);
        expect(lamp(), isFalse);
      }
      expect(keys(game).single.shown, 1);
      await play(game, 1, scenes[1]);
      expect(lamp(), isFalse);
    });

    test('a change of time leaves it in its place, and its key with it',
        () async {
      final scenes = [at('night')];
      final game = await stage(scenes, sources: [moon(0.15, 0.2, 0.3)]);
      await play(game, 0, scenes[0]);
      final home = game.grade.drawnMoon!;
      final arc = game.grade.shownRig.key.arc;
      game.effect(StageEffectStep(const EffectId('transition:night-to-day'),
          settings: EffectSettings(const {'seconds': 6})));
      for (var i = 0; i < 10; i++) {
        game.update(0.1);
        if (!game.grade.litByDrawnMoon) break;
        expect(game.grade.drawnMoon!.x, closeTo(home.x, 1e-9));
        expect(game.grade.drawnMoon!.y, closeTo(home.y, 1e-9));
        expect(game.grade.shownRig.key.arc, closeTo(arc, 1e-9));
      }
    });

    test(
        'a moonlit night has its shape from a drawn moon only, a sunrise never',
        () async {
      final scenes = [at('moonlitNight'), at('sunrise')];
      for (final x in [0.15, 0.85]) {
        final game = await stage(scenes, sources: [moon(x, 0.2, 0.3)]);
        await play(game, 0, scenes[0]);
        expect(keys(game).single.gentle, 1);
        final shadow = game.shadows.shadows.singleWhere((s) => s.role == fox);
        expect(
            shadow.shadow.shear, x < 0.5 ? greaterThan(0.8) : lessThan(-0.8));
        await play(game, 1, scenes[1]);
        expect(keys(game).single.gentle, 0);
      }
      final bare = await stage(scenes, sources: const []);
      await play(bare, 0, scenes[0]);
      expect(keys(bare).single.gentle, 0);
    });

    test('a moon that leaves a moonlit night swings no shadow', () async {
      final scenes = [at('moonlitNight')];
      final game = await stage(scenes, sources: [moon(0.85, 0.2, 0.3)]);
      await play(game, 0, scenes[0]);
      double shear() =>
          game.shadows.shadows.singleWhere((s) => s.role == fox).shadow.shear;
      var before = shear();
      expect(before, lessThan(-0.8));
      game.lights.claimSky('sun', SkyClaim.sunshine);
      for (var i = 0; i < 60; i++) {
        game.update(1 / 30);
        final now = shear();
        expect((now - before).abs(), lessThan(0.3), reason: 'frame $i');
        expect(now, lessThan(2), reason: 'frame $i');
        before = now;
      }
      // The night's own key again: 40 degrees, 1 / tan 40.
      expect(before, closeTo(1.1918, 1e-3));
    });

    test('a moonlight effect comes from it', () async {
      final scenes = [at('night')];
      final game = await stage(scenes, sources: [moon(0.85, 0.2, 0.3)]);
      await play(game, 0, scenes[0]);
      final arc = game.grade.shownRig.key.arc;
      game.effect(StageEffectStep(const EffectId('light:moon'),
          settings: EffectSettings(const {})));
      await advance(game, const Duration(milliseconds: 300));
      expect(game.grade.shownRig.key.strength, greaterThan(0.3));
      expect(game.grade.shownRig.key.arc, closeTo(arc, 1e-9));
      expect(keys(game).single.gentle, 1);
    });

    test('beside a lamp a figure has one shadow, the lamp\'s', () async {
      final scenes = [at('night')];
      final game = await stage(scenes, sources: [
        moon(0.85, 0.2, 0.3),
        PlateLight(const SpriteBox(0.33, 0.5, 0.38, 0.6), LightWords('lamp')),
      ]);
      await play(game, 0, scenes[0]);
      final near = game.shadows.shadows.where((s) => s.role == fox).toList();
      expect(near, hasLength(1));
      expect(near.single.light!.kind, CastLightKind.point);
    });

    test('a room\'s window lets its light in; the room itself has no key',
        () async {
      final scenes = [at('night')];
      final window = PlateLight(const SpriteBox(0.1, 0.3, 0.3, 0.6),
          LightWords('window', glow: const ['optional']));
      for (final withMoon in [true, false]) {
        final game = await stage(scenes, sources: [
          window,
          if (withMoon) moon(0.2, 0.35, 0.1),
        ], setting: const [
          'A cosy kitchen'
        ]);
        await play(game, 0, scenes[0]);
        expect(game.grade.shownRig.key.strength, 0);
        expect(game.lights.windows.ownShafts, hasLength(withMoon ? 1 : 0));
      }
    });
  });

  group('stars, rooms and pitch black (plan light-sources-and-shapes, T4)', () {
    final noDrawnStars =
        screenLights.where((l) => l.light.kind != 'star').toList();
    Scene night([SceneLook? look]) =>
        lightScene('night', look ?? SceneLook(time: const LookId('night')));

    test(
        'a night without drawn stars gets a few faint stars by itself, in the '
        'sky and behind the figures (owner, 2026-12-30)', () async {
      final scenes = [night()];
      final game = await stage(scenes, sources: noDrawnStars);
      await play(game, 0, scenes[0]);
      final stars = game.lights.stars.shown!;
      expect(stars.sky.count, 12);
      expect(stars.sky.shine, StarShine.faint);
      expect(stars.sky.lightsScene, isFalse);
      expect(game.lights.stars.starlight, isNull);
      expect(stars.stars, isNotEmpty);
      final picture = game.grade.picture;
      for (final star in stars.stars) {
        final at = stars.stageOf(star);
        expect(picture.contains(at), isTrue);
        expect(at.dy,
            lessThanOrEqualTo(picture.top + picture.height * 0.3 + 1e-6));
      }
      // A figure in the sky covers the stars behind it.
      expect(stars.cover(),
          containsAll([for (final f in game.figures.values) f.stageBounds]));
    });

    test('drawn stars win: a picture or a cast with a star gets none added',
        () async {
      final scenes = [night()];
      final drawn = await stage(scenes);
      await play(drawn, 0, scenes[0]);
      expect(drawn.lights.stars.drawn, isTrue);
      expect(drawn.lights.stars.shown, isNull);
      // An optional star that doesn't glow is still a drawn star.
      final optional = await stage(scenes, sources: [
        ...noDrawnStars,
        PlateLight(const SpriteBox(0.1, 0.05, 0.15, 0.1),
            LightWords('star', glow: const ['optional'])),
      ]);
      await play(optional, 0, scenes[0]);
      expect(optional.lights.stars.shown, isNull);
      // A cast figure of kind star.
      final cast = await stage(scenes,
          sources: noDrawnStars, words: {'fig-fox': LightWords('star')});
      await play(cast, 0, scenes[0]);
      expect(cast.lights.stars.drawn, isTrue);
      expect(cast.lights.stars.shown, isNull);
    });

    test(
        'none by day, in a room, with the light sources off or the sky as '
        'drawn; dusk has them, dimmer', () async {
      Future<StarLights?> starsOf(SceneLook look,
          {List<String> setting = const []}) async {
        final scenes = [night(look)];
        final game =
            await stage(scenes, sources: noDrawnStars, setting: setting);
        await play(game, 0, scenes[0]);
        return game.lights.stars.shown;
      }

      expect(await starsOf(SceneLook()), isNull);
      for (final time in ['day', 'morning', 'sunset', 'dawn', 'darkRoom']) {
        expect(await starsOf(SceneLook(time: LookId(time))), isNull,
            reason: time);
      }
      expect(
          await starsOf(SceneLook(time: const LookId('night')),
              setting: const ['A cosy kitchen']),
          isNull);
      expect(
          await starsOf(SceneLook(
              time: const LookId('night'), lightSources: LightSources.off)),
          isNull);
      expect(
          await starsOf(SceneLook(
              time: const LookId('night'), skyBodies: SkyBodies.asDrawn)),
          isNull);
      final dusk = (await starsOf(SceneLook(time: const LookId('dusk'))))!;
      expect(dusk.sky.level, closeTo(0.8, 1e-9));
      expect(dusk.brightness, lessThan(1));
    });

    test('the weather scales them: more on a clear night, few under clouds',
        () async {
      Future<int?> countOf(String weather) async {
        final scenes = [
          night(
              SceneLook(time: const LookId('night'), weather: LookId(weather)))
        ];
        final game = await stage(scenes, sources: noDrawnStars);
        await play(game, 0, scenes[0]);
        return game.lights.stars.shown?.sky.count;
      }

      expect(await countOf('clear'), 12);
      expect(await countOf('sunny'), 19);
      expect(await countOf('cloudy'), 4);
      expect(await countOf('rainy'), isNull);
      expect(await countOf('stormy'), isNull);
    });

    test(
        'light:star asks for more: its presets, its settings, its light on '
        'the scene; its end brings the night\'s own back', () async {
      final scenes = [night()];
      final game = await stage(scenes, sources: noDrawnStars);
      await play(game, 0, scenes[0]);
      game.effect(StageEffectStep(const EffectId('light:star:starry')));
      await advance(game, const Duration(milliseconds: 100));
      var stars = game.lights.stars.shown!;
      expect(stars.sky.count, 80);
      expect(stars.sky.shine, StarShine.twinkling);
      expect(game.lights.stars.starlight, isNull);
      final picture = game.grade.picture;
      for (final star in stars.stars) {
        expect(stars.stageOf(star).dy,
            lessThanOrEqualTo(picture.top + picture.height * 0.35 + 1e-6));
      }
      // Shining stars light the scene: a cold, faint lift of the ambient.
      final before = game.grade.groundLift;
      game.effect(StageEffectStep(const EffectId('light:star:shining')));
      await advance(game, const Duration(seconds: 2));
      stars = game.lights.stars.shown!;
      expect(stars.sky.shine, StarShine.shining);
      expect(stars.sky.lightsScene, isTrue);
      final light = game.lights.stars.starlight!;
      expect(light.strength, inInclusiveRange(0.1, 0.3));
      expect(game.grade.groundLift.b, greaterThan(before.b));
      expect(game.grade.groundLift.b, greaterThan(game.grade.groundLift.r));
      // The settings, each by itself.
      game.effect(StageEffectStep(const EffectId('light:star'),
          settings: EffectSettings(
              const {'stars': 'few', 'shine': 'shining', 'starlight': 'yes'})));
      await advance(game, const Duration(milliseconds: 100));
      stars = game.lights.stars.shown!;
      expect(stars.sky.count, 12);
      expect(stars.sky.shine, StarShine.shining);
      expect(stars.sky.lightsScene, isTrue);
      // Without a number the strength picks it.
      game.effect(StageEffectStep(const EffectId('light:star'), strength: 0.9));
      await advance(game, const Duration(milliseconds: 100));
      expect(game.lights.stars.shown!.sky.count, 80);
      expect(game.lights.stars.shown!.sky.lightsScene, isFalse);
      await game.effect(const StageEffectEnd(category: 'light'));
      await advance(game, const Duration(seconds: 2));
      expect(game.lights.stars.shown!.sky.shine, StarShine.faint);
      expect(game.lights.stars.shown!.sky.count, 12);
      expect(game.lights.stars.starlight, isNull);
      expect(game.grade.groundLift, before);
    });

    test(
        'one sky follows another without a jump of the light; a cut takes '
        'the old stars along at once; a step wins over the scene\'s variant',
        () async {
      final scenes = [
        night(SceneLook(
            time: const LookId('night'),
            variants: {'stars': const LookId('stars.many')})),
        lightScene('day', SceneLook(time: const LookId('noon'))),
      ];
      final game = await stage(scenes, sources: noDrawnStars);
      await play(game, 0, scenes[0]);
      expect(game.lights.stars.shown!.sky.count, 80);
      // The step is the later, named wish: fewer stars than the variant's, and they light.
      game.effect(StageEffectStep(const EffectId('light:star'),
          settings: EffectSettings(const {
            'stars': 'some',
            'shine': 'shining',
            'starlight': 'yes'
          })));
      await advance(game, const Duration(seconds: 4));
      expect(game.lights.stars.shown!.sky.count, 30);
      expect(game.lights.stars.shown!.sky.lightsScene, isTrue);
      final settled = game.lights.stars.starlight!.strength;
      // The detail level thins the sky (ADR-0037): another sky, the same light.
      game.lights.stars.factor = 0.6;
      await advance(game, const Duration(milliseconds: 100));
      expect(game.lights.stars.shown!.sky.count, 18);
      expect(game.lights.children.whereType<StarLights>(), hasLength(2));
      expect(game.lights.stars.starlight!.strength,
          inInclusiveRange(settled * 0.85, settled * 1.05));
      // Its end fades the light out with the stars.
      await game.effect(const StageEffectEnd(category: 'light'));
      await advance(game, const Duration(milliseconds: 300));
      expect(game.lights.stars.starlight, isNotNull);
      // A cut to the day: no star of the night fades over the new picture.
      await play(game, 1, scenes[1]);
      expect(game.lights.stars.shown, isNull);
      expect(game.lights.children.whereType<StarLights>(), isEmpty);
      expect(game.lights.stars.starlight, isNull);
    });

    test('no stars of the night\'s own while the view is away (a travel)',
        () async {
      final scenes = [night()];
      final game = await stage(scenes, sources: noDrawnStars);
      await play(game, 0, scenes[0]);
      expect(game.lights.stars.shown, isNotNull);
      game.lights.detach();
      await advance(game, const Duration(milliseconds: 100));
      expect(game.lights.stars.shown, isNull);
    });

    test(
        'no star stands on what is drawn in the sky or leans against it: a '
        'moon, a rainbow, a cloud, a sun that shows (owner, 2026-12-30)',
        () async {
      const cloud = PlateCloud(SpriteBox(0.62, 0.02, 0.8, 0.14));
      final scenes = [night()];
      final game =
          await stage(scenes, sources: noDrawnStars, clouds: const [cloud]);
      await play(game, 0, scenes[0]);
      final area = game.grade.picture;
      // The drawn sky things of this view, where they stand on the stage.
      final view = game.views.single;
      final clouds = view.cloudBoxes;
      expect(clouds, hasLength(1));
      final drawing = view.drawingRect!
          .shift(ui.Offset(view.absolutePosition.x, view.absolutePosition.y));
      ui.Rect boxOf(SpriteBox b) => ui.Rect.fromLTRB(
          drawing.left + b.left * drawing.width,
          drawing.top + b.top * drawing.height,
          drawing.left + b.right * drawing.width,
          drawing.top + b.bottom * drawing.height);
      final drawn = [
        ...clouds,
        boxOf(const SpriteBox(0.4, 0.05, 0.6, 0.25)), // the rainbow
        for (final (:light, :item) in view.lightItems)
          if (light.light.kind == 'moon') item.toAbsoluteRect(),
      ];
      expect(drawn, hasLength(3));
      // The sun layer is hidden at night: it leaves no empty patch in the sky.
      final sun =
          view.lightItems.firstWhere((l) => l.light.light.kind == 'sun').item;
      expect(sun.opacity, lessThan(0.5));
      final sunBox = sun.toAbsoluteRect();
      expect(
          game.lights.stars.shown!.cover().any((c) =>
              c.contains(sunBox.topLeft) && c.contains(sunBox.bottomRight)),
          isFalse);
      void clear(StarLights stars, String what) {
        expect(stars.stars, isNotEmpty, reason: what);
        for (final star in stars.stars) {
          final at = stars.stageOf(star);
          for (final box in drawn) {
            expect(
                box
                    .inflate(starClearance(box.width, box.height) - 1e-6)
                    .contains(at),
                isFalse,
                reason: '$what: $at at $box');
          }
          expect(area.contains(at), isTrue);
        }
      }

      // The night's own stars, then a sky full of them and the shining ones.
      clear(game.lights.stars.shown!, 'the night\'s own');
      for (final id in ['light:star:starry', 'light:star:shining']) {
        game.effect(StageEffectStep(EffectId(id)));
        await advance(game, const Duration(milliseconds: 100));
        final stars = game.lights.stars.shown!;
        expect(stars.sky.count, 80);
        clear(stars, id);
        // Less sky is left than a free one has: fewer stars stand, none on a drawing.
        expect(stars.stars.length, lessThanOrEqualTo(80));
        // What is drawn in the sky also covers a star that comes to stand behind it (a
        // cloud drifts): its boxes are among those no star is drawn in.
        for (final box in drawn) {
          expect(
              stars.cover().any((c) =>
                  c.contains(box.topLeft) && c.contains(box.bottomRight)),
              isTrue);
        }
      }
    });

    test(
        'a sun layer hidden at night is sky like any other; one that shows '
        '(the sky as drawn) is kept clear of', () async {
      final scenes = [
        night(),
        night(SceneLook(
            time: const LookId('night'), skyBodies: SkyBodies.asDrawn)),
      ];
      final game = await stage(scenes, sources: noDrawnStars);
      await play(game, 0, scenes[0]);
      game.effect(StageEffectStep(const EffectId('light:star:starry')));
      await advance(game, const Duration(milliseconds: 100));
      sunOf() => game.views.single.lightItems
          .firstWhere((l) => l.light.light.kind == 'sun')
          .item;
      var sun = sunOf();
      final box = sun.toAbsoluteRect();
      final keepOut = box.inflate(starClearance(box.width, box.height) - 1e-6);
      int onSun() {
        final stars = game.lights.stars.shown!;
        return stars.stars
            .where((s) => keepOut.contains(stars.stageOf(s)))
            .length;
      }

      // Hidden, the sun's place is sky like any other.
      expect(sun.opacity, lessThan(0.5));
      final free = game.lights.stars.shown!.stars.length;
      // The same picture with its sky as drawn: the sun shows, the stars stand clear of it.
      await play(game, 1, scenes[1]);
      game.effect(StageEffectStep(const EffectId('light:star:starry')));
      await advance(game, const Duration(seconds: 2));
      sun = sunOf();
      expect(sun.opacity, greaterThan(0.5));
      expect(sun.toAbsoluteRect(), box);
      expect(onSun(), 0);
      expect(game.lights.stars.shown!.stars.length, lessThanOrEqualTo(free));
    });

    test('asked-for stars play beside drawn stars and with the lights off',
        () async {
      final scenes = [
        night(SceneLook(
            time: const LookId('night'), lightSources: LightSources.off))
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      expect(game.lights.stars.shown, isNull);
      game.effect(StageEffectStep(const EffectId('light:star')));
      await advance(game, const Duration(milliseconds: 100));
      expect(game.lights.stars.shown!.sky.count, 30);
      expect(game.lights.stars.shown!.sky.shine, StarShine.twinkling);
    });

    test('by day asked-for stars wait for the night', () async {
      final scenes = [night(SceneLook(time: const LookId('noon')))];
      final game = await stage(scenes, sources: noDrawnStars);
      await play(game, 0, scenes[0]);
      game.effect(StageEffectStep(const EffectId('light:star:shining')));
      await advance(game, const Duration(milliseconds: 100));
      expect(game.lights.stars.shown, isNull);
      expect(game.lights.stars.starlight, isNull);
    });

    test(
        'reduced motion keeps them still; the least detail shows fewer, '
        'without halos (ADR-0037)', () async {
      final scenes = [night()];
      final game = await stage(scenes, sources: noDrawnStars);
      game.reduceMotion = true;
      await play(game, 0, scenes[0]);
      game.effect(StageEffectStep(const EffectId('light:star:starry')));
      await advance(game, const Duration(milliseconds: 100));
      var stars = game.lights.stars.shown!;
      expect(stars.brightness, 1, reason: 'no fade');
      final star = stars.stars.first;
      final level = stars.levelOf(star);
      await advance(game, const Duration(seconds: 1));
      expect(stars.levelOf(star), level);
      expect(level, 1);
      game.detail = StageDetail.minimal;
      await advance(game, const Duration(milliseconds: 100));
      stars = game.lights.stars.shown!;
      expect(stars.sky.count, 28);
      expect(stars.halos, isFalse);
    });

    test(
        'a room by its setting has no key and no edge glow; its window lays a patch',
        () async {
      final scenes = [lightScene('day', SceneLook(time: const LookId('day')))];
      final game = await stage(scenes, setting: const ['A cosy kitchen']);
      await play(game, 0, scenes[0]);
      expect(game.grade.indoors, isTrue);
      expect(game.grade.shownRig.key.strength, 0);
      expect(game.grade.shownRig.glowStrength, 0);
      expect(game.grade.shownRig.ambientLuminance,
          lessThan(game.grade.rig.ambientLuminance));
      expect(game.lights.litNames, contains('window#0'));
      final outside = await stage(scenes, setting: const ['a sunny meadow']);
      await play(outside, 0, scenes[0]);
      expect(outside.grade.indoors, isFalse);
      expect(outside.grade.shownRig.key.strength, greaterThan(0));
    });

    test(
        'a room\'s lightOn still gets the time\'s spot in the time\'s colour (the kitchen '
        'sample story\'s moonlit night)', () async {
      final scenes = [
        lightScene('night',
            SceneLook(time: const LookId('moonlitNight'), lightOn: fox))
      ];
      final game = await stage(scenes, setting: const ['A cosy kitchen']);
      await play(game, 0, scenes[0]);
      expect(game.grade.indoors, isTrue);
      expect(game.grade.shownRig.key.strength, 0);
      expect(game.lights.timeLightOn, fox);
      expect(game.lights.litNames, contains('lightOn'));
      final spot =
          game.grade.lights.firstWhere((p) => p.rx == StageLights.spotRx);
      expect(spot.colour, game.grade.rig.key.colour);
    });

    test(
        'pitch black: almost no light, every figure glows, the lamp reaches 0.7 of '
        'the dark room with falloff 4 and lights the figure beside it',
        () async {
      final scenes = [
        lightScene('black', SceneLook(time: const LookId('pitchBlack'))),
        lightScene('room', SceneLook(time: const LookId('darkRoom'))),
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      final rig = game.grade.shownRig;
      expect(rig.ambientLuminance, lessThan(0.05));
      expect(rig.practicalFalloff, 4);
      expect(rig.key.strength, 0);
      Practical lamp() =>
          game.grade.practicals.firstWhere((p) => p.colour == 0xFFFFD0A7);
      final black = lamp();
      // The fox stands across the stage: its glow at full strength; the wizard beside the
      // lamp is lit like the picture around it and has none.
      expect(game.figures[fox]!.light.contourGlow, closeTo(0.2, 1e-9));
      final w = game.figures[wizard]!.stageBounds.center;
      final level = lightLevelAt(game.grade.practicals,
          w.dx / StageGeometry.width, w.dy / StageGeometry.height,
          falloff: rig.practicalFalloff);
      expect(level, greaterThanOrEqualTo(0.6));
      expect(game.figures[wizard]!.light.contourGlow, isNull);
      // The speaker's glow is stronger.
      game.lights.speaker((role: fox, cue: null));
      game.update(0.016);
      expect(game.figures[fox]!.light.contourGlow, closeTo(0.32, 1e-9));
      game.lights.speaker(null);
      // The glows are drawn (baked once per figure) above the grade.
      game.render(ui.Canvas(ui.PictureRecorder()));
      expect(game.lighting.contourGlows.baked.keys, contains(fox));

      await play(game, 1, scenes[1]);
      expect(game.grade.shownRig.dark, DarkLook.none);
      expect(game.grade.shownRig.practicalFalloff, 0);
      expect(black.rx, closeTo(lamp().rx * 0.7, 1e-6));
      for (final f in game.figures.values) {
        expect(f.light.contourGlow, isNull);
      }
    });

    test('a child\'s story plays pitch black as a strong night without glows',
        () async {
      final scenes = [
        lightScene('black', SceneLook(time: const LookId('pitchBlack')))
      ];
      final game = await stage(scenes, looks: false);
      game.useLooks(catalog, limits: AudienceLimits.youngChildren);
      await play(game, 0, scenes[0]);
      expect(game.stageLook.timeId, 'night');
      expect(game.stageLook.nightStrength, NightStrength.strong);
      expect(game.grade.shownRig.dark, DarkLook.none);
      for (final f in game.figures.values) {
        expect(f.light.contourGlow, isNull);
      }
    });
  });

  group('drawn windows give light by the time of day (owner, 2026-12-31)', () {
    // Two windows the scan marked as ones that needn't glow, a big and a small one, and a lamp.
    final house = <StageLightSource>[
      PlateLight(const SpriteBox(0.1, 0.3, 0.3, 0.6),
          LightWords('window', glow: const ['optional', 'warm'])),
      PlateLight(const SpriteBox(0.7, 0.4, 0.78, 0.5),
          LightWords('window', glow: const ['optional'])),
      PlateLight(const SpriteBox(0.5, 0.5, 0.55, 0.6), LightWords('lamp')),
    ];
    const kitchen = ['A cosy kitchen'];
    Scene at(String time, {LightSources lights = LightSources.auto}) =>
        lightScene(time, SceneLook(time: LookId(time), lightSources: lights));
    List<String> windowLights(TheaterGame game) =>
        [...game.lights.litNames.where((n) => n.startsWith('window#'))];
    int shafts(TheaterGame game) => game
        .descendants()
        .whereType<DirectedLight>()
        .where((l) => !l.stopping)
        .length;

    test(
        'a house: its windows glow and light what is around them at dusk, in '
        'the blue hour and at night, not by day', () async {
      final scenes = [
        at('noon'),
        at('goldenHour'),
        at('blueHour'),
        at('dusk'),
        at('night'),
        at('moonlitNight'),
      ];
      final game = await stage(scenes, sources: house);
      for (final (i, scene) in scenes.indexed) {
        await play(game, i, scene);
        final dark = i >= 2;
        expect(source(game, 'window').glows, dark, reason: scene.id);
        expect(source(game, 'window', 1).glows, dark, reason: scene.id);
        expect(windowLights(game), dark ? hasLength(2) : isEmpty,
            reason: scene.id);
      }
    });

    test('lightSources: off keeps them dark', () async {
      final scenes = [at('night', lights: LightSources.off)];
      final game = await stage(scenes, sources: house);
      await play(game, 0, scenes[0]);
      expect(source(game, 'window').glows, isFalse);
      expect(windowLights(game), isEmpty);
    });

    test('a window a glow step switched off lights nothing around it',
        () async {
      final scenes = [at('night')];
      final game = await stage(scenes, sources: house);
      await play(game, 0, scenes[0]);
      expect(windowLights(game), hasLength(2));
      await game.effect(GlowStep(const LightSourceTarget(LookId('window')),
          strength: LookStrength.off));
      await advance(game, const Duration(milliseconds: 200));
      expect(source(game, 'window').glows, isFalse);
      expect(source(game, 'window', 1).glows, isTrue);
      expect(windowLights(game), hasLength(1));
    });

    test(
        'a room keeps a patch for every window; light:window on a role '
        'plays on the role', () async {
      final scenes = [at('noon')];
      final game = await stage(scenes,
          sources: [
            for (var i = 0; i < 5; i++)
              PlateLight(SpriteBox(0.1 + i * 0.15, 0.3, 0.2 + i * 0.15, 0.4),
                  LightWords('window', glow: const ['optional'])),
          ],
          setting: kitchen);
      await play(game, 0, scenes[0]);
      expect(windowLights(game), hasLength(5));
      game
          .effect(StageEffectStep(const EffectId('light:window'), target: fox))
          .ignore();
      await advance(game, const Duration(milliseconds: 500));
      expect(source(game, 'window').glows, isFalse);
    });

    test(
        'a room: daylight through the window by day, a glow from outside at '
        'night, the moon\'s patch under a moon', () async {
      final scenes = [at('noon'), at('night'), at('moonlitNight')];
      final game = await stage(scenes, sources: house, setting: kitchen);
      await play(game, 0, scenes[0]);
      expect(source(game, 'window').glows, isFalse);
      expect(windowLights(game), hasLength(2));

      await play(game, 1, scenes[1]);
      expect(source(game, 'window').glows, isTrue);
      expect(windowLights(game), isEmpty);

      await play(game, 2, scenes[2]);
      expect(source(game, 'window').glows, isTrue);
      expect(windowLights(game), hasLength(2));
    });

    test('at most three windows give light around themselves', () async {
      final scenes = [at('night')];
      final game = await stage(scenes, sources: [
        for (var i = 0; i < 6; i++)
          PlateLight(SpriteBox(0.1 + i * 0.12, 0.4, 0.18 + i * 0.12, 0.5),
              LightWords('window')),
      ]);
      await play(game, 0, scenes[0]);
      expect(game.lights.sources.where((s) => s.glows), hasLength(6));
      expect(windowLights(game), hasLength(WindowLights.maxLit));
    });

    test(
        'light:window lights them by day, in a room with a patch, and ends; '
        'bright shines stronger', () async {
      final scenes = [at('noon'), at('night')];
      final game = await stage(scenes, sources: house);
      await play(game, 0, scenes[0]);
      expect(source(game, 'window').glows, isFalse);
      game
          .effect(StageEffectStep(const EffectId('light:window'),
              duration: const Duration(seconds: 3)))
          .ignore();
      await advance(game, const Duration(milliseconds: 500));
      expect(source(game, 'window').glows, isTrue);
      expect(source(game, 'window', 1).glows, isTrue);
      expect(shafts(game), 0);
      await advance(game, const Duration(seconds: 4));
      expect(source(game, 'window').glows, isFalse);

      // In a room at night: a patch on the floor though the night has no key.
      final room = await stage(scenes, sources: house, setting: kitchen);
      await play(room, 1, scenes[1]);
      expect(windowLights(room), isEmpty);
      room
          .effect(StageEffectStep(const EffectId('light:window:bright')))
          .ignore();
      await advance(room, const Duration(milliseconds: 500));
      expect(windowLights(room), hasLength(2));
      double patches() => room.grade.lights
          .where((l) => l.inner == 0.8)
          .map((l) => l.strength)
          .reduce(math.max);
      final bright = patches();
      room
          .effect(StageEffectStep(const EffectId('light:window:faint')))
          .ignore();
      await advance(room, const Duration(milliseconds: 500));
      expect(patches(), lessThan(bright));
    });

    test(
        'a sunbeam draws a shaft from the two biggest windows, golden; one '
        'from the window it names; none without drawn windows', () async {
      final scenes = [at('noon')];
      final game = await stage(scenes,
          sources: [
            ...house,
            PlateLight(
                const SpriteBox(0.4, 0.1, 0.44, 0.15), LightWords('window')),
          ],
          setting: kitchen);
      await play(game, 0, scenes[0]);
      // By day the room's two biggest windows show their own soft shafts (owner, 2026-12-31).
      expect(game.lights.windows.ownShafts, hasLength(2));
      game
          .effect(StageEffectStep(const EffectId('light:window:sunbeam'),
              duration: const Duration(seconds: 3)))
          .ignore();
      await advance(game, const Duration(milliseconds: 500));
      // The sunbeam's shafts replace them: two in all, golden, none doubled.
      expect(shafts(game), 2);
      expect(game.lights.windows.ownShafts, isEmpty);
      final beams = [
        for (final b in game.descendants().whereType<DirectedLight>())
          if (!b.stopping) b,
      ];
      // Each falls into the stage, away from its nearer side, down to the floor.
      for (final (i, b) in beams.indexed) {
        expect(b.strength, LightStrength.normal);
        expect(b.originWidth, game.lights.windows.boxes[i].width);
        expect(b.target.center.dy, greaterThan(b.origin.dy));
        expect(b.target.center.dx > b.origin.dx,
            b.origin.dx < StageGeometry.width / 2);
      }
      expect(source(game, 'window').glows, isTrue);
      await advance(game, const Duration(seconds: 5));
      // It ends: the room's own shafts are back.
      expect(shafts(game), 2);
      expect(game.lights.windows.ownShafts, hasLength(2));

      game
          .effect(StageEffectStep(const EffectId('light:window:sunbeam'),
              source: const LightSourceTarget(LookId('window'), index: 1),
              duration: const Duration(seconds: 3)))
          .ignore();
      await advance(game, const Duration(milliseconds: 500));
      // One asked shaft from the window it names, the room's own from the biggest one beside
      // it: still two.
      expect(shafts(game), 2);
      expect(game.lights.windows.ownShafts.single.origin,
          game.lights.windows.boxes.first.center);
      // Only the window it names lights up.
      expect(source(game, 'window').glows, isFalse);
      expect(source(game, 'window', 1).glows, isTrue);

      // A picture without windows: the light plays as before (no window to ask).
      final bare = await stage(scenes, sources: const []);
      await play(bare, 0, scenes[0]);
      bare.effect(StageEffectStep(const EffectId('light:window'))).ignore();
      await advance(bare, const Duration(milliseconds: 500));
      expect(bare.lights.windows.boxes, isEmpty);
    });

    test('reduced motion keeps the windows\' light', () async {
      final scenes = [at('night')];
      final game = await stage(scenes, sources: house);
      game.reduceMotion = true;
      await play(game, 0, scenes[0]);
      expect(source(game, 'window').glows, isTrue);
      expect(windowLights(game), hasLength(2));
    });
  });

  group(
      'a room\'s windows show their shaft of light by themselves (owner, '
      '2026-12-31: "when inside and light shines in from the window, we always '
      'want to see the beam")', () {
    // A big and a small window and a lamp, in a kitchen.
    final house = <StageLightSource>[
      PlateLight(const SpriteBox(0.1, 0.3, 0.3, 0.6),
          LightWords('window', glow: const ['optional', 'warm'])),
      PlateLight(const SpriteBox(0.7, 0.4, 0.78, 0.5),
          LightWords('window', glow: const ['optional'])),
      PlateLight(const SpriteBox(0.5, 0.5, 0.55, 0.6), LightWords('lamp')),
    ];
    const kitchen = ['A cosy kitchen'];
    Scene at(String time, {LightSources lights = LightSources.auto}) =>
        lightScene(time, SceneLook(time: LookId(time), lightSources: lights));
    List<DirectedLight> beams(TheaterGame game) =>
        game.lights.windows.ownShafts;

    test(
        'by day and under a moon: a softer shaft from each window, from the '
        'window down to the floor beside it, in the shaft colour, as strong as '
        'its patch', () async {
      final scenes = [at('noon'), at('moonlitNight')];
      final game = await stage(scenes, sources: house, setting: kitchen);
      // The strongest window patch on the floor now (a patch's inner is the window's 0.8).
      double patch() => game.grade.lights
          .where((l) => l.inner == 0.8)
          .map((l) => l.strength)
          .reduce(math.max);
      await play(game, 0, scenes[0]);
      final day = beams(game);
      expect(day, hasLength(2));
      final boxes = game.lights.windows.boxes;
      for (final (i, b) in day.indexed) {
        final lands =
            windowShaftLanding(x: boxes[i].center.dx, width: boxes[i].width);
        expect(b.origin, boxes[i].center);
        expect(b.target.center.dx, closeTo(lands.x, 1e-9));
        expect(b.target.center.dy, closeTo(lands.y, 1e-9));
        expect(b.target.width, closeTo(lands.width, 1e-9));
        expect(b.target.height, closeTo(lands.height, 1e-9));
        // As wide as its window, without a spot (owner: "full window width without the dot").
        expect(b.originWidth, boxes[i].width);
        expect(lands.from, boxes[i].width);
        expect(b.colour, game.lights.windows.shaftColour);
        expect(b.colour, daylightShaftOf(game.grade.rig.key.colour));
        // Softer than an asked sunbeam (normal at full).
        expect(b.strength, LightStrength.normal);
        expect(b.gain, closeTo(windowShaftGain(patch()), 1e-9));
        expect(b.gain, lessThanOrEqualTo(maxWindowShaftGain));
        // There at once when the scene begins.
        expect(b.level, 1);
      }
      final dayGain = day.first.gain;

      await play(game, 1, scenes[1]);
      await advance(game, const Duration(seconds: 2));
      final moon = beams(game);
      expect(moon, hasLength(2));
      expect(moon.first.colour, game.grade.rig.key.colour);
      // The moon's patch (0.34) is stronger than the noon's (0.16), and so is its shaft; the
      // moon's own colour, the daylight's leaning to a pale gold.
      expect(moon.first.gain, closeTo(windowShaftGain(patch()), 1e-9));
      expect(moon.first.gain, greaterThan(dayGain));
    });

    test('none on a moonless night, in a dark room or pitch black, or outdoors',
        () async {
      final scenes = [
        at('night'),
        at('darkRoom'),
        at('pitchBlack'),
      ];
      final game = await stage(scenes, sources: house, setting: kitchen);
      for (final (i, scene) in scenes.indexed) {
        await play(game, i, scene);
        expect(beams(game), isEmpty, reason: scene.id);
      }
      // A house seen from outside, by day and under a moon.
      final outside = [at('noon'), at('moonlitNight')];
      final street = await stage(outside, sources: house);
      for (final (i, scene) in outside.indexed) {
        await play(street, i, scene);
        expect(beams(street), isEmpty, reason: scene.id);
        expect(street.descendants().whereType<DirectedLight>(), isEmpty);
      }
    });

    test(
        'none while the light sources are off, in a rig as drawn, or from a '
        'window a glow step switched off', () async {
      final off = [at('noon', lights: LightSources.off)];
      final game = await stage(off, sources: house, setting: kitchen);
      await play(game, 0, off[0]);
      expect(beams(game), isEmpty);

      final plain = [at('noon')];
      final drawn =
          await stage(plain, sources: house, setting: kitchen, looks: false);
      await play(drawn, 0, plain[0]);
      expect(drawn.grade.rig.isAsDrawn, isTrue);
      expect(beams(drawn), isEmpty);

      final room = await stage(plain, sources: house, setting: kitchen);
      await play(room, 0, plain[0]);
      expect(beams(room), hasLength(2));
      await room.effect(GlowStep(const LightSourceTarget(LookId('window')),
          strength: LookStrength.off));
      await advance(room, const Duration(seconds: 2));
      expect(beams(room), hasLength(1));
      expect(
          beams(room).single.origin, room.lights.windows.boxes.single.center);
    });

    test('at most two, from the biggest windows', () async {
      final scenes = [at('noon')];
      final game = await stage(scenes,
          sources: [
            for (var i = 0; i < 5; i++)
              PlateLight(
                  SpriteBox(0.05 + i * 0.18, 0.3, 0.12 + i * 0.18 + i * 0.01,
                      0.4 + i * 0.02),
                  LightWords('window', glow: const ['optional'])),
          ],
          setting: kitchen);
      await play(game, 0, scenes[0]);
      expect(game.lights.litNames.where((n) => n.startsWith('window#')),
          hasLength(5));
      expect(beams(game), hasLength(WindowLights.maxShafts));
      final biggest = game.lights.windows.boxes.take(2).map((b) => b.center);
      expect(beams(game).map((b) => b.origin), biggest);
    });

    test(
        'a light:window without a shaft gives them in a moonless night, its '
        'faint one fainter', () async {
      final scenes = [at('night')];
      final game = await stage(scenes, sources: house, setting: kitchen);
      await play(game, 0, scenes[0]);
      expect(beams(game), isEmpty);
      game.effect(StageEffectStep(const EffectId('light:window'))).ignore();
      await advance(game, const Duration(seconds: 2));
      expect(beams(game), hasLength(2));
      final mild = beams(game).first.gain;
      game
          .effect(StageEffectStep(const EffectId('light:window:faint')))
          .ignore();
      await advance(game, const Duration(seconds: 3));
      expect(beams(game).first.gain, lessThan(mild));
    });

    test('a change of time fades them out and in, never at once', () async {
      final scenes = [at('noon')];
      final game = await stage(scenes, sources: house, setting: kitchen);
      await play(game, 0, scenes[0]);
      final shown = beams(game).first;
      final full = shown.gain;
      game.effect(LookStep(time: LookIds.night)).ignore();
      // The daylight fades with the time, and the shaft with it.
      await advance(game, const Duration(milliseconds: 500));
      expect(shown.isMounted, isTrue);
      expect(shown.gain * shown.level, inExclusiveRange(0, full));
      await advance(game, const Duration(seconds: 5));
      expect(beams(game), isEmpty);
      expect(shown.isMounted, isFalse);

      game.effect(LookStep(time: const LookId('noon'))).ignore();
      // The shaft comes as the daylight does, fading in.
      for (var i = 0; i < 50 && beams(game).isEmpty; i++) {
        await advance(game, const Duration(milliseconds: 100));
      }
      final back = beams(game);
      expect(back, isNotEmpty);
      expect(back.first.level, inExclusiveRange(0, 1), reason: 'fading in');
      await advance(game, const Duration(seconds: 5));
      expect(beams(game), hasLength(2));
      expect(beams(game).first.level, 1);
    });

    test('reduced motion keeps them, still', () async {
      final scenes = [at('noon')];
      final game = await stage(scenes, sources: house, setting: kitchen);
      game.reduceMotion = true;
      await play(game, 0, scenes[0]);
      expect(beams(game), hasLength(2));
      expect(beams(game).every((b) => b.reduceMotion), isTrue);
    });

    test('they play at every detail level', () async {
      final scenes = [at('noon')];
      final game = await stage(scenes, sources: house, setting: kitchen);
      game.detail = StageDetail.minimal;
      await play(game, 0, scenes[0]);
      expect(beams(game), hasLength(2));
    });
  });

  group('drawn sky bodies follow the time (owner, 2026-12-31)', () {
    // A sun, a moon and a star painted on the plate, beside a lamp.
    const sunBox = SpriteBox(0.7, 0.05, 0.9, 0.25);
    final painted = <StageLightSource>[
      PlateLight(sunBox, LightWords('sun')),
      PlateLight(const SpriteBox(0.1, 0.05, 0.3, 0.25), LightWords('moon')),
      PlateLight(const SpriteBox(0.45, 0.05, 0.55, 0.15), LightWords('star')),
      PlateLight(const SpriteBox(0.6, 0.5, 0.65, 0.6), LightWords('lamp')),
    ];

    test(
        'the shipped times: which show a sun, which a moon and stars (both at '
        'dawn and dusk)', () {
      final sun = <String>[], moon = <String>[];
      for (final time in catalog.definitions(DefinitionAxis.time)) {
        final look = catalog.time(time.id).look;
        if (skyBodyShown('sun', look)) sun.add(time.id);
        if (skyBodyShown('moon', look)) moon.add(time.id);
        expect(skyBodyShown('star', look), skyBodyShown('moon', look));
        expect(skyBodyShown('lamp', look), isTrue);
      }
      expect(sun, [
        'day',
        'dawn',
        'sunrise',
        'morning',
        'noon',
        'afternoon',
        'goldenHour',
        'sunset',
      ]);
      expect(moon, [
        'dawn',
        'sunrise',
        'goldenHour',
        'sunset',
        'blueHour',
        'dusk',
        'night',
        'moonlitNight',
      ]);
    });

    test(
        'a sun, a moon and a star painted on the plate hide under their sky '
        'when the time hides them; as drawn keeps them', () async {
      final scenes = [
        lightScene('day', SceneLook()),
        lightScene('night', SceneLook(time: LookIds.night)),
        lightScene('both',
            SceneLook(time: LookIds.night, skyBodies: SkyBodies.asDrawn)),
      ];
      final game = await stage(scenes, sources: painted);
      await play(game, 0, scenes[0]);
      final covers = game.views.single.skyCovers;
      expect(covers, hasLength(3), reason: 'no cover for the lamp');
      expect(covers.every((c) => c.cover.ready), isTrue);
      expect(source(game, 'sun'), (shown: 1.0, glows: true));
      expect(source(game, 'moon'), (shown: 0.0, glows: false));
      expect(source(game, 'star'), (shown: 0.0, glows: false));
      expect(source(game, 'lamp').shown, 1);

      await play(game, 1, scenes[1]);
      expect(source(game, 'sun'), (shown: 0.0, glows: false));
      expect(source(game, 'moon'), (shown: 1.0, glows: true));
      expect(source(game, 'star').shown, 1);
      final sun =
          game.views.single.skyCovers.firstWhere((c) => c.box == sunBox).cover;
      expect(sun.hidden, 1);

      await play(game, 2, scenes[2]);
      expect(source(game, 'sun').shown, 1);
      expect(source(game, 'moon').shown, 1);
      expect(source(game, 'star').shown, 1);
    });

    test('a painted sun fades with the change of time, and comes back',
        () async {
      final scenes = [lightScene('day', SceneLook())];
      final game = await stage(scenes, sources: painted);
      await play(game, 0, scenes[0]);
      game.effect(LookStep(time: LookIds.night)).ignore();
      await advance(game, const Duration(milliseconds: 300));
      expect(source(game, 'sun').shown, inExclusiveRange(0, 1));
      expect(source(game, 'moon').shown, inExclusiveRange(0, 1));
      await advance(game, const Duration(seconds: 4));
      expect(source(game, 'sun').shown, 0);
      expect(source(game, 'moon').shown, 1);
      game.effect(LookStep(time: LookIds.day)).ignore();
      await advance(game, const Duration(seconds: 4));
      expect(source(game, 'sun').shown, 1);
      expect(source(game, 'moon').shown, 0);
    });

    test(
        'a painted body under its sky counts for nothing (review of the '
        'lighting code, S4): no sun for the probe, no key from a hidden moon',
        () async {
      final scenes = [
        lightScene('day', SceneLook()),
        lightScene('moonlit', SceneLook(time: const LookId('moonlitNight'))),
      ];
      final game = await stage(scenes, sources: painted);
      await play(game, 0, scenes[0]);
      expect(game.lights.suns, hasLength(1));
      await play(game, 1, scenes[1]);
      expect(source(game, 'sun').shown, 0);
      expect(game.lights.suns, isEmpty);
      // The painted moon is the key's place while it shows, not once sunshine hides it.
      expect(game.grade.drawnArc, isNotNull);
      game.effect(StageEffectStep(const EffectId('light:sun'))).ignore();
      await advance(game, const Duration(seconds: 3));
      expect(source(game, 'moon').shown, 0);
      expect(game.grade.drawnArc, isNull);
    });

    test('at dusk the sun is gone and the moon and stars show', () async {
      final scenes = [
        lightScene('dusk', SceneLook(time: const LookId('dusk')))
      ];
      final game = await stage(scenes, sources: painted);
      await play(game, 0, scenes[0]);
      expect(source(game, 'sun').shown, 0);
      expect(source(game, 'moon').shown, 1);
      expect(source(game, 'star').shown, 1);
    });

    test('the night\'s stars may stand where the hidden sun was painted',
        () async {
      final scenes = [lightScene('night', SceneLook(time: LookIds.night))];
      final onlySun = [painted.first];
      final game = await stage(scenes, sources: onlySun);
      await play(game, 0, scenes[0]);
      final view = game.views.single;
      final drawing = view.drawingRect!
          .shift(ui.Offset(view.absolutePosition.x, view.absolutePosition.y));
      final box = ui.Rect.fromLTRB(
          drawing.left + sunBox.left * drawing.width,
          drawing.top + sunBox.top * drawing.height,
          drawing.left + sunBox.right * drawing.width,
          drawing.top + sunBox.bottom * drawing.height);
      game.effect(StageEffectStep(const EffectId('light:star:starry')));
      await advance(game, const Duration(milliseconds: 100));
      final stars = game.lights.stars.shown!;
      expect(stars.cover().any((c) => c.overlaps(box)), isFalse);
      expect(stars.stars.any((s) => box.contains(stars.stageOf(s))), isTrue);
      // As drawn, the sun stays and the stars keep clear of it.
      final kept = [
        lightScene('night',
            SceneLook(time: LookIds.night, skyBodies: SkyBodies.asDrawn))
      ];
      final other = await stage(kept, sources: onlySun);
      await play(other, 0, kept[0]);
      other.effect(StageEffectStep(const EffectId('light:star:starry')));
      await advance(other, const Duration(milliseconds: 100));
      final keptStars = other.lights.stars.shown!;
      expect(keptStars.stars.any((s) => box.contains(keptStars.stageOf(s))),
          isFalse);
    });
  });

  group('sunshine and night exclude each other (owner, 2026-12-31)', () {
    test('the light words that claim the sky', () {
      expect(skyClaimOf('sun'), SkyClaim.sunshine);
      expect(skyClaimOf('moon'), SkyClaim.night);
      expect(skyClaimOf('star'), SkyClaim.night);
      expect(skyClaimOf('light:sun'), SkyClaim.sunshine);
      expect(skyClaimOf('light:sun:warm'), SkyClaim.sunshine);
      expect(skyClaimOf('light:moon'), SkyClaim.night);
      expect(skyClaimOf('light:star:starry'), SkyClaim.night);
      expect(skyClaimOf('light:lamp'), isNull);
      for (final word in ['lamp', 'candle', 'fire', 'window', 'light', '']) {
        expect(skyClaimOf(word), isNull, reason: word);
      }
    });

    test(
        'sunshine a step adds at night fades the drawn moon and stars and the '
        'night\'s own out; its end brings them back', () async {
      final scenes = [lightScene('night', SceneLook(time: LookIds.night))];
      final game = await stage(scenes, sources: [
        ...screenLights,
        PlateLight(const SpriteBox(0.7, 0.4, 0.8, 0.5), LightWords('moon')),
      ], words: {
        'fig-fox': LightWords('star')
      });
      await play(game, 0, scenes[0]);
      expect(source(game, 'moon', 0).shown, 1);
      expect(source(game, 'moon', 1).shown, 1);
      expect(source(game, 'star').shown, 1);
      expect(game.figures[fox]!.light.visibility, 1);
      game.effect(StageEffectStep(const EffectId('light:sun'))).ignore();
      await advance(game, const Duration(milliseconds: 300));
      expect(source(game, 'moon', 0).shown, inExclusiveRange(0, 1));
      expect(source(game, 'moon', 1).shown, inExclusiveRange(0, 1));
      expect(source(game, 'star').shown, inExclusiveRange(0, 1));
      await advance(game, const Duration(seconds: 3));
      expect(source(game, 'moon', 0), (shown: 0.0, glows: false));
      expect(source(game, 'moon', 1), (shown: 0.0, glows: false));
      expect(source(game, 'star'), (shown: 0.0, glows: false));
      expect(game.figures[fox]!.light.visibility, 0);
      // The sunshine brings the drawn sun out, with its glow.
      expect(source(game, 'sun'), (shown: 1.0, glows: true));
      await game.effect(const StageEffectEnd(category: 'light'));
      await advance(game, const Duration(seconds: 3));
      expect(source(game, 'moon', 0).shown, 1);
      expect(source(game, 'moon', 1).shown, 1);
      expect(source(game, 'star').shown, 1);
    });

    test('sunshine hides the stars a step or the night added', () async {
      final scenes = [lightScene('night', SceneLook(time: LookIds.night))];
      final game = await stage(scenes, sources: const []);
      await play(game, 0, scenes[0]);
      expect(game.lights.stars.shown, isNotNull, reason: 'the night\'s own');
      game.effect(StageEffectStep(const EffectId('light:sun'))).ignore();
      await advance(game, const Duration(seconds: 3));
      expect(game.lights.stars.shown, isNull);
      // Stars asked for after the sunshine win: the later light counts.
      game
          .effect(StageEffectStep(const EffectId('light:star:starry')))
          .ignore();
      await advance(game, const Duration(seconds: 3));
      expect(game.lights.stars.shown?.sky.count, 80);
    });

    test(
        'moonlight a step adds by day hides the drawn sun and brings the drawn '
        'moon out', () async {
      final scenes = [lightScene('day', SceneLook())];
      final game = await stage(scenes, sources: [
        ...screenLights,
        PlateLight(const SpriteBox(0.7, 0.4, 0.8, 0.5), LightWords('sun')),
      ]);
      await play(game, 0, scenes[0]);
      expect(source(game, 'sun', 0).shown, 1);
      expect(source(game, 'moon').shown, 0);
      game.effect(StageEffectStep(const EffectId('light:moon'))).ignore();
      await advance(game, const Duration(milliseconds: 300));
      expect(source(game, 'sun', 0).shown, inExclusiveRange(0, 1));
      expect(source(game, 'moon').shown, inExclusiveRange(0, 1));
      await advance(game, const Duration(seconds: 3));
      expect(source(game, 'sun', 0), (shown: 0.0, glows: false));
      expect(source(game, 'sun', 1), (shown: 0.0, glows: false));
      expect(source(game, 'moon'), (shown: 1.0, glows: true));
      await game.effect(const StageEffectEnd(category: 'light'));
      await advance(game, const Duration(seconds: 3));
      expect(source(game, 'sun', 0).shown, 1);
      expect(source(game, 'sun', 1).shown, 1);
      expect(source(game, 'moon').shown, 0);
    });

    test(
        'stars a step adds take the sun away only while the time shows stars: '
        'at sunset, not by day', () async {
      Future<double> sunWith(String time) async {
        final scenes = [lightScene(time, SceneLook(time: LookId(time)))];
        final game = await stage(scenes);
        await play(game, 0, scenes[0]);
        expect(source(game, 'sun').shown, 1, reason: time);
        game.effect(StageEffectStep(const EffectId('light:star'))).ignore();
        await advance(game, const Duration(seconds: 3));
        return source(game, 'sun').shown;
      }

      expect(await sunWith('day'), 1, reason: 'no stars by day, the sun stays');
      expect(await sunWith('sunset'), 0);
    });

    test(
        'a night scene\'s painted sun stands hidden as soon as its cover is '
        'there, without a fade; the cover lies under the drawn clouds',
        () async {
      final scenes = [lightScene('night', SceneLook(time: LookIds.night))];
      final game = await stage(scenes, sources: [
        PlateLight(const SpriteBox(0.7, 0.05, 0.9, 0.25), LightWords('sun')),
      ], clouds: const [
        PlateCloud(SpriteBox(0.6, 0.02, 0.8, 0.14))
      ]);
      await game.beginScene(0, scenes[0]);
      final view = game.views.single;
      final cover = view.skyCovers.single.cover;
      for (var i = 0; i < 200 && !cover.ready; i++) {
        await advance(game, const Duration(milliseconds: 16));
      }
      expect(cover.ready, isTrue);
      await advance(game, const Duration(milliseconds: 16));
      expect(cover.hidden, 1);
      expect(cover.priority, lessThan(view.drawnClouds!.priority));
    });

    test(
        'as drawn keeps the drawing under any added light; a new scene starts '
        'without the last one\'s claim', () async {
      final scenes = [
        lightScene('night',
            SceneLook(time: LookIds.night, skyBodies: SkyBodies.asDrawn)),
        lightScene('next', SceneLook(time: LookIds.night)),
      ];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      game.effect(StageEffectStep(const EffectId('light:sun'))).ignore();
      await advance(game, const Duration(seconds: 3));
      expect(source(game, 'moon').shown, 1);
      expect(source(game, 'star').shown, 1);
      expect(source(game, 'sun').shown, 1);
      await play(game, 1, scenes[1]);
      expect(source(game, 'moon').shown, 1);
      expect(source(game, 'sun').shown, 0);
    });

    test('a lamp a step adds claims nothing', () async {
      final scenes = [lightScene('night', SceneLook(time: LookIds.night))];
      final game = await stage(scenes);
      await play(game, 0, scenes[0]);
      game.effect(StageEffectStep(const EffectId('light:lamp'))).ignore();
      await advance(game, const Duration(seconds: 3));
      expect(source(game, 'moon').shown, 1);
      expect(source(game, 'star').shown, 1);
    });
  });
}
