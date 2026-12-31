// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/app/demo/sample_show.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart'
    show SpokenLine, VoiceSource;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../support/stage_sound.dart';

/// A voice that speaks every line at once and records it.
class InstantVoice implements VoiceSource {
  final List<String> lines = [];

  @override
  Future<void> prepare(Iterable<SpokenLine> lines) async {}

  @override
  Future<void> speak(SpokenLine line) async {
    lines.add(line.text);
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}
}

/// Every step of [script], children of `together` groups and travel steps included.
Iterable<TimelineStep> allSteps(StoryScript script) sync* {
  for (final scene in script.scenes) {
    for (final step in [...?scene.travel?.during, ...scene.timeline]) {
      yield step;
      if (step is TogetherStep) yield* step.steps;
    }
  }
}

void main() {
  for (final language in ['de', 'en']) {
    group('sampleShow($language)', () {
      final script = sampleShow(language);

      test('is valid without warnings and 30–90 s long', () {
        final validation = validateScript(script);
        expect(validation, isA<ValidScript>());
        expect((validation as ValidScript).warnings, isEmpty);
        final length = estimateLength(script);
        expect(length, greaterThanOrEqualTo(const Duration(seconds: 30)));
        expect(length, lessThanOrEqualTo(const Duration(seconds: 90)));
      });

      test('uses every step kind, narrator and role lines', () {
        final kinds = allSteps(script).map((s) => s.runtimeType).toSet();
        expect(
            kinds,
            containsAll([
              SayStep, EnterStep, ExitStep, MoveStep, WaitStep, BounceStep,
              WiggleStep, SpinStep, FlipStep, ScaleStep, TogetherStep, //
            ]));
        final speakers =
            allSteps(script).whereType<SayStep>().map((s) => s.speaker);
        expect(speakers.whereType<Narrator>(), isNotEmpty);
        expect(speakers.whereType<RoleSpeaker>(), isNotEmpty);
      });

      test('has 3 scenes, at most 4 roles and all scenery for player-scenery',
          () {
        expect(script.scenes, hasLength(3));
        expect(script.cast.length, lessThanOrEqualTo(4));
        final scenes = script.scenes;
        expect(scenes.map((s) => s.backdrop), contains(isA<ImageBackdrop>()));
        expect(
            scenes
                .map((s) => s.backdrop)
                .whereType<CanvasBackdrop>()
                .where((canvas) => canvas.items.isNotEmpty),
            isNotEmpty);
        expect(scenes.first.transition, isA<Cut>(),
            reason: 'the opening reveals the first scene');
        expect(scenes.map((s) => s.transition.runtimeType),
            containsAll([Change, Pan]));
        expect(scenes.where((s) => s.travel != null), hasLength(1));
      });

      test('the pan carries a role over into the next scene', () {
        final scenes = script.scenes;
        final pan = scenes.indexWhere((s) => s.transition is Pan);
        expect(pan, greaterThan(0));
        final carried = scenes[pan].onStage.map((p) => p.role).toSet();
        // On stage at the end of the previous scene: on stage at its start or entered, not exited.
        final before = scenes[pan - 1];
        final onStage = {for (final p in before.onStage) p.role};
        for (final step in [
          for (final s in before.timeline)
            ...(s is TogetherStep ? s.steps : [s])
        ]) {
          if (step is EnterStep) onStage.add(step.role);
          if (step is ExitStep) onStage.remove(step.role);
        }
        expect(carried.intersection(onStage), isNotEmpty);
      });
    });
  }

  test('the two language versions differ only in their text', () {
    final de = sampleShow('de');
    final en = sampleShow('en');
    expect(de.cast.map((c) => c.id), en.cast.map((c) => c.id));
    expect(de.scenes.map((s) => s.id), en.scenes.map((s) => s.id));
    expect(de.cast.first.name, isNot(en.cast.first.name));
    expect(sampleShow('fr').cast.first.name, en.cast.first.name);
  });

  test('the voice language has a region', () {
    expect(sampleShowVoiceLanguage('de'), 'de-DE');
    expect(sampleShowVoiceLanguage('en'), 'en-US');
  });

  testWidgets('the sample show plays to the end on the stage', (tester) async {
    tester.view.physicalSize = const Size(1180, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    final voice = InstantVoice();
    final script = validateScript(sampleShow('en')) as ValidScript;
    await tester.pumpWidget(ProviderScope(
        overrides: stageSoundOverrides(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: TheaterScreen(
            script: script,
            language: 'en-US',
            images: const DemoImages(),
            voice: voice,
          ),
        )));
    final game = tester
        .widgetList(find.byWidgetPredicate(
            (w) => w.runtimeType.toString().startsWith('GameWidget')))
        .map((w) => (w as dynamic).game)
        .single as FlameGame;
    // Rendering and decoding the demo drawings is real engine work, which fake time never
    // completes: give it real time until the stage has loaded.
    final loading = Stopwatch()..start();
    while (!game.isLoaded) {
      expect(loading.elapsed, lessThan(const Duration(seconds: 60)),
          reason: 'stage not loaded');
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    const frame = Duration(milliseconds: 100);
    var elapsed = Duration.zero;
    while (find.byKey(const ValueKey('replay')).evaluate().isEmpty) {
      expect(elapsed, lessThan(const Duration(seconds: 120)));
      // The stage decodes each next scene's drawings while a scene plays: real time for that too.
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 2)));
      await tester.pump(frame);
      elapsed += frame;
    }
    expect(voice.lines,
        hasLength(allSteps(script.script).whereType<SayStep>().length));
    // At the end the owl, the fox, the hedgehog and the oak are drawn from the demo drawings
    // (placeholders are not sprites).
    expect(game.descendants().whereType<SpriteComponent>().length,
        greaterThanOrEqualTo(4));
    expect(tester.takeException(), isNull);
  });
}
