// SPDX-License-Identifier: AGPL-3.0-or-later

// The speaker's head point and the build phase (plan scan-follow-ups, the speaker-cue flake):
// Flame's `GameWidget` runs `game.update(0)` inside its `LayoutBuilder` whenever it is rebuilt
// or resized. If the head moved since the last tick (a new line, a changed cue), writing
// `speakerHead` there notified the caption overlay's `ValueListenableBuilder<Offset?>` during
// build: "setState() or markNeedsBuild() called during build" (seen twice on Android in
// `integration_test/speaker_cues_test.dart`).

import 'dart:typed_data';

import 'package:flame/game.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption_style.dart';
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart';
import 'package:kritzel_theater/features/theater/stage/domain/theater_images.dart';
import 'package:kritzel_theater/features/theater/captions/presentation/caption_overlay.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:material_ui/material_ui.dart';

class _NoImages implements TheaterImages {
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

const _fox = RoleId('fox');
const _hedgehog = RoleId('hedgehog');

void main() {
  for (final (size, label) in const [
    (Size(844, 390), 'phone landscape'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    testWidgets(
        'a rebuild of the stage in the frame a new speaker starts notifies '
        'the bubble after the build ($label)', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final game = TheaterGame(
        cast: const [
          CastMember(id: _fox, name: 'Fox', figure: FigureRef('fox')),
          CastMember(
              id: _hedgehog, name: 'Hedgehog', figure: FigureRef('hedgehog')),
        ],
        scenes: const [],
        images: _NoImages(),
        cueStyle: SpeakerCueStyle.glow,
      );
      addTearDown(() {
        game.caption.dispose();
        game.speakerHead.dispose();
        game.captionFacts.dispose();
      });
      late StateSetter rebuild;
      await tester.pumpWidget(MaterialApp(
        home: StatefulBuilder(builder: (context, setState) {
          rebuild = setState;
          return Stack(fit: StackFit.expand, children: [
            GameWidget(game: game),
            CaptionOverlay(
              caption: game.caption,
              stageBox: Offset.zero & size,
              style: CaptionStyle.bubble,
              facts: game.captionFacts,
            ),
          ]);
        }),
      ));
      await tester.pump();
      await game.loaded;
      final scene = game.beginScene(
        0,
        Scene(id: 's', transition: const Cut(), onStage: const [
          Placement(role: _fox, at: StagePoint(0.3, 0.8)),
          Placement(
              role: _hedgehog, at: StagePoint(0.7, 0.8), facing: Facing.left),
        ]),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await scene;
      game.showCaption(
          const Caption(speakerName: 'Fox', text: 'Hello!', role: _fox));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      final foxHead = game.speakerHead.value;
      expect(foxHead, isNotNull);
      expect(find.byKey(const ValueKey('speechBubble')), findsOneWidget);

      // After this frame's tick (the game loop's ticker was scheduled first), the line
      // changes and the screen rebuilds: the GameWidget's LayoutBuilder runs update(0).
      SchedulerBinding.instance.scheduleFrameCallback((_) {
        game.showCaption(const Caption(
            speakerName: 'Hedgehog', text: 'Hi, Fox!', role: _hedgehog));
        rebuild(() {});
      });
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
      expect(game.speakerHead.value, isNot(foxHead),
          reason: 'the head follows the change after the build');
      // The facts too: written after the build, for the new line.
      expect(game.captionFacts.value.line, same(game.caption.value));
      expect(game.captionFacts.value.speaker, isNotNull);
      expect(find.byKey(const ValueKey('speechBubble')), findsOneWidget);
    });
  }
}
