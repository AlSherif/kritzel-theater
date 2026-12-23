// SPDX-License-Identifier: AGPL-3.0-or-later

// The eleven script enums the theater mirrors (review "Lighting & looks", F8): every value maps
// to the theater's twin of the same name. The seven lighting enums go through the exhaustive
// switches of script_twins.dart; the four older pairs (mood, style, the figure and stage effect
// kinds) are still reached by name in theater_game.dart (until plan editor-scene-looks), so
// this test is their guard: a value added on the script's side without a twin fails here.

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

  group('the pairs theater_game.dart maps by name', () {
    /// The names of [values] that [twins] has no value for.
    Set<String> withoutTwin(List<Enum> values, List<Enum> twins) {
      final names = {for (final t in twins) t.name};
      return {
        for (final v in values)
          if (!names.contains(v.name)) v.name
      };
    }

    test('mood and style', () {
      expect(withoutTwin(script.StoryMood.values, EffectMood.values), isEmpty);
      expect(
          withoutTwin(script.StoryStyle.values, EffectStyle.values), isEmpty);
      // The style goes both ways (TheaterGame.style).
      expect(
          withoutTwin(EffectStyle.values, script.StoryStyle.values), isEmpty);
    });

    test('figure and stage effect kinds; the rest the game plays itself', () {
      // `rest` returns a figure from a kept pose (TheaterGame._figureEffect), never by name.
      expect(withoutTwin(script.FigureEffectKind.values, EffectKind.values),
          {'rest'});
      // Thunder and the rainbow play as scene looks (SceneLookLayer), never by name.
      expect(withoutTwin(script.StageEffectKind.values, EffectKind.values),
          {'thunder', 'rainbow'});
    });
  });
}
