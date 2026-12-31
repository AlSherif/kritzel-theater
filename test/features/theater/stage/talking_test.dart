// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption.dart';
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart';
import 'package:kritzel_theater/features/theater/stage/domain/theater_images.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/figure_component.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

import 'speaker_cue_test.dart'
    show advance, cast, fox, foxLine, hedgehog, ms, narratorLine, twoOnStage;
import 'theater_game_test.dart' show pngBytes;

// Talking on stage (plan mouths, T4): the fox's sprite has a mouth, the hedgehog's has none
// and the owl is a placeholder. While a role's line plays its mouth opens and closes and closes
// after the line; a role without a mouth wobbles a little about its feet, unless the speaker cue
// already moves it; the narrator moves nobody; under reduced motion nothing moves.

const _mouth = SpriteBox(0.4, 0.3, 0.6, 0.4);

/// The fox with a mouth, the hedgehog without one, the owl a placeholder.
class _MouthImages implements TheaterImages {
  _MouthImages(this.png);

  final Uint8List png;

  @override
  Future<FigureImage?> figure(FigureRef figure) async => switch (figure.id) {
        'fig-fox' => FigureImage(png, mouth: _mouth),
        'fig-hedgehog' => FigureImage(png),
        _ => null,
      };

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async => null;

  @override
  Future<List<int>?> palette(DrawingRef drawing) async => null;

  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing) async => const [];

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async => const [];

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async => null;

  @override
  Future<List<String>> setting(DrawingRef drawing) async => const [];
}

const _hedgehogLine =
    Caption(speakerName: 'Hedgehog', text: 'Hi!', role: hedgehog);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List png;

  setUpAll(() async => png = await pngBytes(40, 80));

  Future<TheaterGame> stage(SpeakerCueStyle style) async {
    final game = await initializeGame(() => TheaterGame(
        cast: cast,
        scenes: const [],
        images: _MouthImages(png),
        cueStyle: style));
    await twoOnStage(game);
    return game;
  }

  /// The largest mouth opening and wobble seen over [steps] × 20 ms.
  Future<(double, double)> watch(
      TheaterGame game, FigureComponent figure, int steps) async {
    var open = 0.0, angle = 0.0;
    for (var i = 0; i < steps; i++) {
      await advance(game, ms * 20);
      if (figure.mouthOpen > open) open = figure.mouthOpen;
      if (figure.talkAngle.abs() > angle) angle = figure.talkAngle.abs();
    }
    return (open, angle);
  }

  test('a role with a mouth opens and closes it while its line plays',
      () async {
    final game = await stage(SpeakerCueStyle.glow);
    final fox0 = game.figures[fox]!;
    expect(fox0.hasMouth, isTrue);
    expect(game.figures[hedgehog]!.hasMouth, isFalse);
    expect(fox0.mouthOpen, 0);

    game.showCaption(foxLine);
    expect(fox0.talking, isTrue);
    expect(fox0.talkMotion, TalkMotion.mouth);
    var opened = 0, closed = 0;
    var wasOpen = false;
    for (var i = 0; i < 100; i++) {
      await advance(game, ms * 20);
      expect(fox0.mouthOpen, inInclusiveRange(0, FigureComponent.mouthOpenMax));
      final open = fox0.mouthOpen > 0.15;
      if (open && !wasOpen) opened++;
      if (!open && wasOpen) closed++;
      wasOpen = open;
      expect(fox0.talkAngle, 0, reason: 'a mouth, no wobble');
    }
    // About five changes a second: over 2 s several openings and closings.
    expect(opened, greaterThanOrEqualTo(3));
    expect(closed, greaterThanOrEqualTo(3));
    expect(game.figures[hedgehog]!.talking, isFalse);

    game.clearCaption();
    expect(fox0.talking, isFalse);
    expect(fox0.mouthOpen, 0, reason: 'closed after the line');
    final (open, _) = await watch(game, fox0, 10);
    expect(open, 0);
  });

  test('a role without a mouth wobbles a little, and stops after the line',
      () async {
    final game = await stage(SpeakerCueStyle.glow);
    final hog = game.figures[hedgehog]!;
    game.showCaption(_hedgehogLine);
    expect(hog.talkMotion, TalkMotion.wobble);
    final (_, angle) = await watch(game, hog, 50);
    expect(angle, greaterThan(0.02));
    expect(angle, lessThanOrEqualTo(3 * 3.1416 / 180 + 1e-9));
    game.clearCaption();
    await advance(game, ms * 250);
    expect(hog.talkAngle, 0);
  });

  test('no wobble when the speaker cue already moves the figure', () async {
    final game = await stage(SpeakerCueStyle.wiggle);
    final hog = game.figures[hedgehog]!;
    game.showCaption(_hedgehogLine);
    expect(hog.talking, isTrue);
    expect(hog.talkMotion, isNull);
    final (_, angle) = await watch(game, hog, 30);
    expect(angle, 0);
    // The mouth still moves under a moving cue.
    game.showCaption(foxLine);
    final (open, _) = await watch(game, game.figures[fox]!, 30);
    expect(open, greaterThan(0.1));
  });

  test('the narrator moves nobody', () async {
    final game = await stage(SpeakerCueStyle.glow);
    game.showCaption(narratorLine);
    for (final figure in game.figures.values) {
      expect(figure.talking, isFalse);
    }
    final (open, _) = await watch(game, game.figures[fox]!, 20);
    final (_, angle) = await watch(game, game.figures[hedgehog]!, 20);
    expect((open, angle), (0, 0));
  });

  test('under reduced motion neither the mouth nor the wobble moves', () async {
    final game = await stage(SpeakerCueStyle.glow);
    game.reduceMotion = true;
    game.showCaption(foxLine);
    final fox0 = game.figures[fox]!;
    expect(fox0.talkMotion, isNull);
    final (open, _) = await watch(game, fox0, 30);
    expect(open, 0);
    game.showCaption(_hedgehogLine);
    final (_, angle) = await watch(game, game.figures[hedgehog]!, 30);
    expect(angle, 0);

    // Switched on mid-line, the mouth closes at once.
    game
      ..reduceMotion = false
      ..showCaption(foxLine);
    await watch(game, fox0, 30);
    game.reduceMotion = true;
    expect(fox0.mouthOpen, 0);
  });

  test('a mouth only on a sprite: a placeholder or an unusable box has none',
      () {
    expect(const SpriteBox(0.4, 0.3, 0.6, 0.4).usable, isTrue);
    expect(const SpriteBox(0.4, 0.3, 0.4, 0.4).usable, isFalse);
    expect(const SpriteBox(-0.1, 0.3, 0.6, 0.4).usable, isFalse);
  });

  test('a figure leaving during its line stops talking', () async {
    final game = await stage(SpeakerCueStyle.glow);
    final fox0 = game.figures[fox]!;
    game.showCaption(foxLine);
    await advance(game, ms * 100);
    await game.beginScene(
        1,
        Scene(id: 't', transition: const Cut(), onStage: const [
          Placement(role: hedgehog, at: StagePoint(0.7, 0.8)),
        ]));
    game.update(0);
    expect(fox0.talking, isFalse);
    expect(fox0.mouthOpen, 0);
  });
}
