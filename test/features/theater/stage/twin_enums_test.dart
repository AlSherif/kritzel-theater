// SPDX-License-Identifier: AGPL-3.0-or-later

// The nine script enums the theater mirrors (review "Lighting & looks", F8): every value maps
// to the theater's twin of the same name, through the exhaustive switches of script_twins.dart
// (the seven lighting enums since plan review-fixes-lighting-looks; mood and style since plan
// editor-scene-looks). A value added on the script's side fails the theater's build; this test
// guards that each maps to the twin of its name. The effect kinds left the script with format
// v6 (plan effects-round-2): the stage maps effect ids to its renderers.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart' as script;
import 'package:kritzel_theater/features/theater/effects/effects.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/script_twins.dart';

void main() {
  /// Every value of [values] mapped by [twin] keeps its name.
  void sameNames<S extends Enum, T extends Enum>(
      List<S> values, T Function(S) twin) {
    for (final value in values) {
      expect(twin(value).name, value.name, reason: '$value');
    }
  }

  group('the lighting twins (exhaustive switches)', () {
    test('focus kinds', () {
      sameNames(script.FocusKind.values, focusHintOf);
      expect(FocusHint.values, hasLength(script.FocusKind.values.length));
    });

    test('particles kinds: the built-in ones; custom plays by its spec', () {
      sameNames([
        for (final k in script.ParticlesKind.values)
          if (k != script.ParticlesKind.custom) k
      ], directedKindOf);
      expect(() => directedKindOf(script.ParticlesKind.custom),
          throwsArgumentError);
      expect(DirectedKind.values, hasLength(3));
    });

    test('particle shapes', () {
      sameNames(script.ParticleShape.values, toolkitShapeOf);
      expect(
          ToolkitShape.values, hasLength(script.ParticleShape.values.length));
    });

    test('particle sources: the target is a point, the edges are the edges',
        () {
      expect(
          particleSourceOf(script.ParticleSource.target), ParticleSource.point);
      sameNames([
        for (final s in script.ParticleSource.values)
          if (s != script.ParticleSource.target) s
      ], particleSourceOf);
    });

    test('wash region, motion and blend', () {
      sameNames(script.WashRegion.values, washRegionOf);
      sameNames(script.WashMotion.values, washMotionOf);
      sameNames(script.WashBlend.values, washBlendOf);
      expect(WashRegion.values, hasLength(script.WashRegion.values.length));
      expect(WashMotion.values, hasLength(script.WashMotion.values.length));
      expect(WashBlend.values, hasLength(script.WashBlend.values.length));
    });
  });

  group('the mood, the style and the effect kinds (exhaustive switches)', () {
    test('mood and style, the style both ways', () {
      sameNames(script.StoryMood.values, effectMoodOf);
      sameNames(script.StoryStyle.values, effectStyleOf);
      sameNames(EffectStyle.values, storyStyleOf);
      expect(EffectMood.values, hasLength(script.StoryMood.values.length));
      expect(EffectStyle.values, hasLength(script.StoryStyle.values.length));
    });

    test('effect ids play the renderers of format v5 by their prefix', () {
      const figures = {
        'figure:bow': EffectKind.bow,
        'figure:stretch': EffectKind.stretch,
        'figure:squash': EffectKind.squash,
        'figure:tilt': EffectKind.tilt,
        'figure:shake': EffectKind.shake,
        'figure:wobble': EffectKind.wobble,
        'figure:hop': EffectKind.hop,
        'figure:fall-over': EffectKind.fallOver,
        'figure:grow': EffectKind.grow,
        'figure:shrink': EffectKind.shrink,
        'figure:hop:high': EffectKind.hop,
      };
      for (final MapEntry(:key, :value) in figures.entries) {
        expect(figureEffectKindOf(script.EffectId(key)), value, reason: key);
      }
      // `rest` returns a figure from a kept pose (TheaterGame._figureEffect), never as an
      // effect; an unknown id plays nothing.
      expect(figureEffectKindOf(script.EffectIds.figureRest), isNull);
      expect(figureEffectKindOf(const script.EffectId('figure:twirl')), isNull);
      const stage = {
        'magic:sparkle': StagePlay.sparkle,
        'transition:day-to-night': StagePlay.night,
        'transition:night-to-day': StagePlay.day,
        'light': StagePlay.light,
        'light:warm': StagePlay.light,
        'weather:rain': StagePlay.rain,
        'weather:wind': StagePlay.wind,
        'weather:clouds': StagePlay.clouds,
        'weather:snow': StagePlay.snow,
        'weather:thunder': StagePlay.thunder,
        'weather:rainbow': StagePlay.rainbow,
        'weather:rain:heavy': StagePlay.rain,
      };
      for (final MapEntry(:key, :value) in stage.entries) {
        expect(stagePlayOf(script.EffectId(key)), value, reason: key);
      }
      expect(stagePlayOf(const script.EffectId('shadow:area')), isNull);
      for (final play in StagePlay.values) {
        if (play == StagePlay.thunder || play == StagePlay.rainbow) {
          // Thunder and the rainbow play as scene looks (SceneLookLayer), never as effects.
          expect(() => effectKindOfStage(play), throwsArgumentError);
        } else {
          expect(effectKindOfStage(play).name, play.name);
        }
      }
    });

    test('an end ends the plays it names, a category all of its plays', () {
      expect(stagePlaysEndedBy(const script.StageEffectEnd()), isNull);
      expect(
          stagePlaysEndedBy(const script.StageEffectEnd(
              effect: script.EffectIds.weatherRain)),
          {StagePlay.rain});
      expect(
          stagePlaysEndedBy(const script.StageEffectEnd(category: 'weather')), {
        StagePlay.rain,
        StagePlay.wind,
        StagePlay.clouds,
        StagePlay.snow,
        StagePlay.thunder,
        StagePlay.rainbow,
      });
      expect(
          stagePlaysEndedBy(const script.StageEffectEnd(
              effect: script.EffectId('weather:rain:heavy'))),
          {StagePlay.rain});
      expect(stagePlaysEndedBy(const script.StageEffectEnd(category: 'light')),
          {StagePlay.light});
    });
  });
}
