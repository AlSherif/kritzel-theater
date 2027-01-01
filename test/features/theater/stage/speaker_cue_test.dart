// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption.dart';
import 'package:kritzel_theater/features/theater/effects/effects_model.dart'
    show AudienceLimits;
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart';
import 'package:kritzel_theater/features/theater/stage/domain/theater_images.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/figure_component.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

import 'scene_looks_test.dart' show catalog;

class NoImages implements TheaterImages {
  @override
  Future<FigureImage?> figure(FigureRef figure) async => null;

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

const fox = RoleId('fox');
const hedgehog = RoleId('hedgehog');
const owl = RoleId('owl');

final cast = [
  const CastMember(id: fox, name: 'Fox', figure: FigureRef('fig-fox')),
  const CastMember(
      id: hedgehog, name: 'Hedgehog', figure: FigureRef('fig-hedgehog')),
  const CastMember(id: owl, name: 'Owl', figure: FigureRef('fig-owl')),
];

TheaterGame newGame(SpeakerCueStyle style) => TheaterGame(
    cast: cast, scenes: const [], images: NoImages(), cueStyle: style);

Future<void> advance(TheaterGame game, Duration duration) async {
  var left = duration.inMicroseconds / Duration.microsecondsPerSecond;
  while (left > 1e-9) {
    final dt = math.min(1 / 60, left);
    game.update(dt);
    left -= dt;
    await Future<void>.delayed(Duration.zero);
  }
  await Future<void>.delayed(Duration.zero);
}

/// Fox at the left, hedgehog at the right.
Future<void> twoOnStage(TheaterGame game) async {
  await game.beginScene(
    0,
    Scene(id: 's', transition: const Cut(), onStage: const [
      Placement(role: fox, at: StagePoint(0.3, 0.8)),
      Placement(role: hedgehog, at: StagePoint(0.7, 0.8), facing: Facing.left),
    ]),
  );
  game.update(0);
}

/// Whether the speaker's light (the grade's shade, plan lights-and-toolkit, Decision 8) keeps
/// [figure] lit: inside its ellipse, or no shade at all.
bool litBySpeaker(TheaterGame game, FigureComponent figure) {
  final shade = game.grade.shadeTarget;
  if (shade == null) return true;
  if (shade.isEmpty) return false;
  final c = figure.stageBounds.center;
  final dx = (c.dx - shade.center.dx) / (shade.width / 2);
  final dy = (c.dy - shade.center.dy) / (shade.height / 2);
  return dx * dx + dy * dy <= 1;
}

/// The spotlight's darkness at normal strength (0.25 + 0.4 · 0.6).
const spotlightDarkness = 0.49;

const foxLine = Caption(speakerName: 'Fox', text: 'Hello!', role: fox);
const narratorLine = Caption(speakerName: null, text: 'Once upon a time.');

const ms = Duration(milliseconds: 1);

bool moved(FigureComponent figure, SpeakerCueStyle style) => switch (style) {
      SpeakerCueStyle.glow => figure.glowOpacity > 0.3,
      SpeakerCueStyle.wiggle => figure.cueAngle.abs() > 0.001,
      SpeakerCueStyle.breathe => figure.cueScale > 1.001,
      SpeakerCueStyle.hop => figure.cueLift > 1,
      _ => false,
    };

void main() {
  for (final style in [
    SpeakerCueStyle.glow,
    SpeakerCueStyle.wiggle,
    SpeakerCueStyle.breathe,
    SpeakerCueStyle.hop,
  ]) {
    testWithGame<TheaterGame>(
        '${style.name} starts with the line and ends at rest with it',
        () => newGame(style), (game) async {
      await twoOnStage(game);
      final speaker = game.figures[fox]!;
      final other = game.figures[hedgehog]!;
      expect(speaker.cueAtRest, isTrue);

      game.showCaption(foxLine);
      expect(game.speakerCue, (role: fox, style: style));
      // The hop is at its top halfway through its 300 ms; the others are faded in after 200 ms.
      var sawCue = false;
      for (var i = 0; i < 40; i++) {
        await advance(game, ms * 15);
        sawCue |= moved(speaker, style);
      }
      expect(sawCue, isTrue);
      expect(speaker.cueStyle, style);
      expect(other.cueAtRest, isTrue);
      if (style == SpeakerCueStyle.hop) {
        // One hop only.
        expect(speaker.cueLift, 0);
      }

      game.clearCaption();
      expect(game.speakerCue, isNull);
      await advance(game, ms * 250);
      expect(speaker.cueAtRest, isTrue);
      expect(speaker.cueStyle, isNull);
    });
  }

  testWithGame<TheaterGame>('the hop is 4 % of the stage height high',
      () => newGame(SpeakerCueStyle.hop), (game) async {
    await twoOnStage(game);
    final speaker = game.figures[fox]!;
    game.showCaption(foxLine);
    var top = 0.0;
    for (var i = 0; i < 30; i++) {
      await advance(game, ms * 10);
      top = math.max(top, speaker.cueLift);
    }
    expect(top, closeTo(StageGeometry.height * 0.04, 1));
  });

  testWithGame<TheaterGame>(
      'a cue composed with a move and a wiggle ends in their exact end state',
      () => newGame(SpeakerCueStyle.wiggle), (game) async {
    await twoOnStage(game);
    final speaker = game.figures[fox]!;
    game.showCaption(foxLine);
    final target = StageGeometry.position(const StagePoint(0.5, 0.7));
    var walked = false;
    var wiggled = false;
    speaker
        .walkTo(target, const Duration(milliseconds: 700))
        .then((_) => walked = true);
    speaker
        .wiggle(const Duration(milliseconds: 500))
        .then((_) => wiggled = true);
    await advance(game, ms * 800);
    expect(walked && wiggled, isTrue);
    expect(speaker.position, target);
    expect(speaker.turnAngle, 0);
    expect(speaker.lift, 0);
    expect(speaker.cueAngle, isNot(0));

    game.clearCaption();
    await advance(game, ms * 250);
    expect(speaker.cueAtRest, isTrue);
    expect(speaker.position, target);
  });

  testWithGame<TheaterGame>(
      'spotlight darkens the stage outside the speaker and restores it',
      () => newGame(SpeakerCueStyle.spotlight), (game) async {
    await twoOnStage(game);
    final speaker = game.figures[fox]!;
    final other = game.figures[hedgehog]!;
    game.showCaption(foxLine);
    await advance(game, ms * 500);
    // Plan lights-and-toolkit, Decision 8: the whole stage darkens around the speaker's light
    // (the grade's shade), the other figures with it; no figure is dimmed on its own.
    expect(game.grade.shadeDarkness, closeTo(spotlightDarkness, 1e-6));
    expect(litBySpeaker(game, speaker), isTrue);
    expect(litBySpeaker(game, other), isFalse);
    expect(other.brightness, 1);
    expect(speaker.brightness, 1);
    expect(speaker.cueAtRest, isTrue);

    // A figure entering under the spotlight darkens with the stage.
    final entering = game.animate(const EnterStep(owl, StagePoint(0.9, 0.8),
        from: StageDirection.right, duration: Duration(milliseconds: 100)));
    await advance(game, ms * 400);
    await entering;
    expect(litBySpeaker(game, game.figures[owl]!), isFalse);

    game.clearCaption();
    await advance(game, ms * 500);
    expect(game.grade.shadeTarget, isNull);
    expect(game.grade.shadeDarkness, 0);
  });

  for (final style in SpeakerCueStyle.values) {
    final vignette =
        style == SpeakerCueStyle.glow || style == SpeakerCueStyle.spotlight;
    testWithGame<TheaterGame>(
        'the narrator gets ${vignette ? 'the vignette' : 'nothing'} '
        'with ${style.name}',
        () => newGame(style), (game) async {
      await twoOnStage(game);
      game.showCaption(narratorLine);
      expect(game.speakerCue, (role: null, style: style));
      await advance(game, ms * 300);
      if (vignette) {
        expect(game.vignette.opacity, inInclusiveRange(0.15, 0.25));
      } else {
        expect(game.vignette.opacity, 0);
      }
      for (final figure in game.figures.values) {
        expect(figure.cueAtRest, isTrue);
        expect(figure.brightness, 1);
      }
      game.clearCaption();
      await advance(game, ms * 250);
      expect(game.vignette.opacity, 0);
    });
  }

  testWithGame<TheaterGame>('a speaker that is not on stage gets no cue',
      () => newGame(SpeakerCueStyle.spotlight), (game) async {
    await twoOnStage(game);
    game.showCaption(const Caption(speakerName: 'Owl', text: 'Hoo', role: owl));
    await advance(game, ms * 300);
    for (final figure in game.figures.values) {
      expect(figure.brightness, 1);
      expect(figure.cueAtRest, isTrue);
    }
    expect(game.vignette.opacity, 0);
    expect(game.speakerHead.value, isNull);
  });

  testWithGame<TheaterGame>('removing a figure mid-cue leaves it at rest',
      () => newGame(SpeakerCueStyle.breathe), (game) async {
    await twoOnStage(game);
    final speaker = game.figures[fox]!;
    game.showCaption(foxLine);
    await advance(game, ms * 400);
    expect(speaker.cueScale, greaterThan(1));

    await game.animate(const ExitStep(fox,
        toward: StageDirection.left, duration: Duration.zero));
    await advance(game, ms * 50);
    expect(speaker.isMounted, isFalse);
    expect(speaker.cueAtRest, isTrue);
    expect(speaker.cueStyle, isNull);
    expect(game.speakerHead.value, isNull);
    game.clearCaption();
    await advance(game, ms * 300);
  });

  testWithGame<TheaterGame>('the speaker entering during its line gets the cue',
      () => newGame(SpeakerCueStyle.glow), (game) async {
    await twoOnStage(game);
    game.showCaption(const Caption(speakerName: 'Owl', text: 'Hoo', role: owl));
    final entering = game.animate(const EnterStep(owl, StagePoint(0.5, 0.8),
        from: StageDirection.left, duration: Duration(milliseconds: 300)));
    await advance(game, ms * 400);
    await entering;
    expect(game.figures[owl]!.glowOpacity, greaterThan(0.6),
        reason: 'clearly visible (owner, 2026-12-14)');
  });

  testWithGame<TheaterGame>('reduced motion shows the moving styles as glow',
      () => newGame(SpeakerCueStyle.wiggle), (game) async {
    await twoOnStage(game);
    game.reduceMotion = true;
    final speaker = game.figures[fox]!;
    game.showCaption(foxLine);
    expect(game.speakerCue, (role: fox, style: SpeakerCueStyle.glow));
    await advance(game, ms * 400);
    expect(speaker.cueAngle, 0);
    expect(speaker.glowOpacity, greaterThan(0.3));
    for (final style in SpeakerCueStyle.values) {
      expect(style.shown(reduceMotion: true),
          style.moves ? SpeakerCueStyle.glow : style);
    }
  });

  testWithGame<TheaterGame>('a style change applies to the line on screen',
      () => newGame(SpeakerCueStyle.glow), (game) async {
    await twoOnStage(game);
    final speaker = game.figures[fox]!;
    final other = game.figures[hedgehog]!;
    game.showCaption(foxLine);
    await advance(game, ms * 300);
    // The glow darkens the stage a little (0.1 + 0.25 · 0.6), the spotlight more.
    expect(game.grade.shadeDarkness, closeTo(0.25, 1e-6));
    game.cueStyle = SpeakerCueStyle.spotlight;
    await advance(game, ms * 500);
    expect(speaker.glowOpacity, 0);
    expect(game.grade.shadeDarkness, closeTo(spotlightDarkness, 1e-6));
    expect(litBySpeaker(game, other), isFalse);
  });

  testWithGame<TheaterGame>(
      'the speaker head is the top centre of the speaking figure',
      () => newGame(SpeakerCueStyle.none), (game) async {
    await twoOnStage(game);
    final speaker = game.figures[fox]!;
    game.showCaption(foxLine);
    game.update(0);
    final head = game.speakerHead.value!;
    expect(head.dx, closeTo(speaker.position.x, 1e-6));
    expect(head.dy,
        closeTo(speaker.position.y - StageGeometry.figureHeight, 1e-6));
    game.clearCaption();
    game.update(0);
    expect(game.speakerHead.value, isNull);
  });

  testWithGame<TheaterGame>(
      'glow, dimming and vignette render', () => newGame(SpeakerCueStyle.glow),
      (game) async {
    await twoOnStage(game);
    game.showCaption(foxLine);
    game.figures[hedgehog]!.setDimmed(true);
    game.vignette.show(true);
    await advance(game, ms * 300);
    final recorder = ui.PictureRecorder();
    game.render(ui.Canvas(recorder));
    recorder.endRecording().dispose();
    expect(game.figures[fox]!.glowOpacity, greaterThan(0));
    expect(game.figures[hedgehog]!.brightness, lessThan(1));
    expect(game.vignette.opacity, greaterThan(0));
  });

  testWithGame<TheaterGame>(
      'spotlight: a speaker entering during its line darkens the stage',
      () => newGame(SpeakerCueStyle.spotlight), (game) async {
    await twoOnStage(game);
    game.showCaption(const Caption(speakerName: 'Owl', text: 'Hoo', role: owl));
    await advance(game, ms * 300);
    // Not on stage yet: no light to darken around.
    expect(game.grade.shadeTarget, isNull);
    final entering = game.animate(const EnterStep(owl, StagePoint(0.5, 0.8),
        from: StageDirection.left, duration: Duration(milliseconds: 300)));
    await advance(game, ms * 400);
    await entering;
    await advance(game, ms * 400);
    expect(game.grade.shadeDarkness, closeTo(spotlightDarkness, 1e-6));
    expect(litBySpeaker(game, game.figures[owl]!), isTrue);
    expect(litBySpeaker(game, game.figures[fox]!), isFalse);
    expect(litBySpeaker(game, game.figures[hedgehog]!), isFalse);
  });

  testWithGame<TheaterGame>(
      'spotlight: the stage brightens again when the speaker leaves mid-line',
      () => newGame(SpeakerCueStyle.spotlight), (game) async {
    await twoOnStage(game);
    game.showCaption(foxLine);
    await advance(game, ms * 500);
    final other = game.figures[hedgehog]!;
    expect(litBySpeaker(game, other), isFalse);
    final exit = game.animate(const ExitStep(fox,
        toward: StageDirection.left, duration: Duration(milliseconds: 200)));
    await advance(game, ms * 600);
    await exit;
    expect(game.grade.shadeTarget, isNull);
    expect(game.caption.value, foxLine);
  });

  testWithGame<TheaterGame>('a pan ends the cue of a speaker that stays behind',
      () => newGame(SpeakerCueStyle.spotlight), (game) async {
    await twoOnStage(game);
    game.showCaption(foxLine);
    await advance(game, ms * 300);
    final other = game.figures[hedgehog]!;
    final pan = game.beginScene(
      1,
      Scene(
          id: 'p',
          transition: const Pan(
              toward: StageDirection.right,
              duration: Duration(milliseconds: 400)),
          onStage: const [
            Placement(role: hedgehog, at: StagePoint(0.5, 0.8)),
          ]),
    );
    await advance(game, ms * 700);
    await pan;
    expect(game.figures.containsKey(fox), isFalse);
    expect(other.brightness, 1);
  });

  testWithGame<TheaterGame>(
      'the hop of a speaker entering during its line comes after it arrived',
      () => newGame(SpeakerCueStyle.hop), (game) async {
    await twoOnStage(game);
    game.showCaption(const Caption(speakerName: 'Owl', text: 'Hoo', role: owl));
    final entering = game.animate(const EnterStep(owl, StagePoint(0.5, 0.8),
        from: StageDirection.left, duration: Duration(milliseconds: 600)));
    var liftWhileWalking = 0.0;
    var walked = false;
    entering.then((_) => walked = true);
    while (!walked) {
      await advance(game, ms * 16);
      liftWhileWalking = math.max(liftWhileWalking, game.figures[owl]!.cueLift);
    }
    expect(liftWhileWalking, 0);
    var top = 0.0;
    for (var i = 0; i < 30; i++) {
      await advance(game, ms * 10);
      top = math.max(top, game.figures[owl]!.cueLift);
    }
    expect(top, greaterThan(StageGeometry.height * 0.03));
  });

  testWithGame<TheaterGame>(
      "the speaker's glow and the key's lit edge draw together "
      '(plan lit-figures-and-shadows)',
      () => newGame(SpeakerCueStyle.glow)
        ..useLooks(catalog, limits: AudienceLimits.asWritten), (game) async {
    await game.beginScene(
      0,
      Scene(
          id: 'morning',
          transition: const Cut(),
          look:
              SceneLook(time: const LookId('morning'), weather: LookIds.clear),
          onStage: const [
            Placement(role: fox, at: StagePoint(0.3, 0.8)),
            Placement(role: hedgehog, at: StagePoint(0.7, 0.8)),
          ]),
    );
    await advance(game, ms * 1500);
    game.showCaption(const Caption(speakerName: 'Fox', text: 'Hi', role: fox));
    await advance(game, ms * 400);
    final speaker = game.figures[fox]!;
    expect(speaker.glowOpacity, greaterThan(0.3));
    expect(speaker.light.key?.side, 'left');
    expect(game.figures[hedgehog]!.light.key?.side, 'left');
    final recorder = ui.PictureRecorder();
    game.render(ui.Canvas(recorder));
    recorder.endRecording().dispose();
    expect(speaker.light.mapped, isTrue);
    expect(speaker.glowOpacity, greaterThan(0.3));
  });
}
