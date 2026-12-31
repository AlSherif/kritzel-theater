// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/audience_prefs.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/stage_sound.dart';
import 'support/parent_gate.dart';
import 'support/quiet_hints.dart';
import 'support/start_app.dart';
import 'support/look_finders.dart';

/// "Who are the stories for?" on a real device with the real preferences (plan story-audiences):
/// start screen → settings (parent gate) → AI → four choices with the looks' names, kids chosen →
/// "For the little ones" → stored → the AI settings closed and opened again: still chosen, and the
/// gateway's setting reads `little`. Screenshot `story-audience-<locale>`. Then the stage: the same
/// thunderstorm plays its gentle variants for the little ones and as written for kids
/// (screenshots `story-audience-stage-little` and `story-audience-stage-child`), and the built-in
/// sample show, which has no story, plays the soft stage once the family chose "For the little
/// ones" (screenshot `story-audience-sample-show-little`).
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();

  /// Pumps until [finder] shows; fails with a clear message after [limit] of real time (the
  /// setting is read through a platform channel that `pumpAndSettle` doesn't wait for).
  Future<void> waitFor(WidgetTester tester, Finder finder, String what,
      {Duration limit = const Duration(seconds: 20)}) async {
    final clock = Stopwatch()..start();
    while (finder.evaluate().isEmpty && clock.elapsed < limit) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
    if (finder.evaluate().isEmpty) fail('$what did not show within $limit');
    await tester.pumpAndSettle();
  }

  for (final locale in const [Locale('en'), Locale('de')]) {
    testWidgets(
        'picks "For the little ones" and finds it kept in '
        '${locale.languageCode}', (tester) async {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final l10n = lookupAppLocalizations(locale);
      final prefs = AudiencePrefs();
      // Leave the device as other tests expect it: the default audience.
      await prefs.saveAudience(AiAudience.child);
      addTearDown(() => prefs.saveAudience(AiAudience.child));

      await binding.convertFlutterSurfaceToImage();
      await pumpKritzelApp(tester);
      await tester.pumpAndSettle();

      Future<void> openAiSettings() async {
        // below the fold of a tablet held sideways: the hub scrolls
        await tester.ensureVisible(find.byKey(const ValueKey('settingsAi')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('settingsAi')));
        await tester.pumpAndSettle();
        await waitFor(tester, find.byKey(const ValueKey('aiAudience-little')),
            'the audience card');
      }

      // The audience card's own choices (the way choice above it has radios too).
      final card = find.byKey(const ValueKey('aiAudience'));
      String? selected() => tester
          .widget<RadioGroup<String>>(find.descendant(
              of: card, matching: find.byType(RadioGroup<String>)))
          .groupValue;

      await tester.tap(find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();
      await passParentGate(tester);
      await tester.pumpAndSettle();
      await openAiSettings();

      // Four choices in order, with the looks' names; kids is the default.
      expect([
        for (final tile in tester.widgetList<RadioListTile<String>>(
            find.descendant(
                of: card,
                matching:
                    find.byType(RadioListTile<String>, skipOffstage: false))))
          tile.value
      ], [
        'little',
        'child',
        'teen',
        'adult'
      ]);
      expect(selected(), 'child');
      final little = find.byKey(const ValueKey('aiAudience-little'));
      for (final name in [
        l10n.audienceLittle,
        l10n.audienceChild,
        l10n.audienceTeen,
        l10n.audienceAdult,
      ]) {
        expect(
            find.descendant(
                of: card, matching: find.text(name, skipOffstage: false)),
            findsOneWidget,
            reason: name);
      }

      await tester.ensureVisible(little);
      await tester.pumpAndSettle();
      await tester.tap(little);
      await tester.pumpAndSettle();
      // Stored at once: the gateway reads it for the next request.
      final clock = Stopwatch()..start();
      while ((await prefs.rules()).audience != AiAudience.little &&
          clock.elapsed < const Duration(seconds: 10)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect((await prefs.rules()).audience, AiAudience.little);
      // The card shows a choice once it is stored (`CurrentAudienceNotifier.setAudience`
      // awaits the write, then sets its state), so it is waited for like the store: on a
      // stalled emulator the write can come back after the tap's ripple has settled.
      final shown = Stopwatch()..start();
      while (selected() != 'little' &&
          shown.elapsed < const Duration(seconds: 10)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(selected(), 'little');
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await binding.takeScreenshot('story-audience-${locale.languageCode}');

      // Close the AI settings and open them again: the choice is kept.
      // (`pageBack` looks for the tooltip 'Back', which reads 'Zurück' in German.)
      await goBack(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('aiAudience-little')), findsNothing);
      await openAiSettings();
      expect(selected(), 'little');
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('aiAudience-little')),
              matching: find.text(l10n.audienceLittle)),
          findsOneWidget);
    });
  }

  testWidgets(
      'the built-in sample show plays the soft stage once "For the little '
      'ones" is chosen', (tester) async {
    const locale = Locale('en');
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final prefs = AudiencePrefs();
    await prefs.saveAudience(AiAudience.little);
    addTearDown(() => prefs.saveAudience(AiAudience.child));
    // The Flame stage animates continuously: show every frame, and never pumpAndSettle while
    // it runs.
    final policy = binding.framePolicy;
    binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
    addTearDown(() => binding.framePolicy = policy);

    await binding.convertFlutterSurfaceToImage();
    await pumpKritzelApp(tester);
    await tester.pumpAndSettle();
    final start = find.byKey(const ValueKey('playSampleShow'));
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();
    await tester.tap(start);

    // A show without a story: it has no audience of its own and follows the setting.
    TheaterProbe? probe;
    final clock = Stopwatch()..start();
    while (probe == null || probe.sceneIndex == null) {
      if (clock.elapsed > const Duration(seconds: 90)) {
        fail('the sample show did not start within 90 s');
      }
      await tester.pump(const Duration(milliseconds: 100));
      final screen = find.byType(TheaterScreen);
      if (screen.evaluate().isNotEmpty) {
        probe = TheaterScreen.probeOf(tester.element(screen));
      }
    }
    expect(tester.widget<TheaterScreen>(find.byType(TheaterScreen)).audience,
        isNull);
    expect(probe.softStage, isTrue);
    // Let the opening pass, across several frames (CI's emulators draw a few a second).
    final settle = Stopwatch()..start();
    while (settle.elapsed < const Duration(seconds: 6)) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await binding.takeScreenshot('story-audience-sample-show-little');
    await tester.tap(find.byKey(const ValueKey('close')));
    final closing = Stopwatch()..start();
    while (find.byType(TheaterScreen).evaluate().isNotEmpty &&
        closing.elapsed < const Duration(seconds: 20)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(TheaterScreen), findsNothing);
  });

  testWidgets(
      'a thunderstorm plays soft for the little ones and as written for kids',
      (tester) async {
    await binding.convertFlutterSurfaceToImage();
    final script = switch (validateScript(_stormShow())) {
      ValidScript() && final valid => valid,
      InvalidScript(:final issues) => throw StateError('$issues'),
    };

    Future<({String? lightning, String? clouds})> play(
        StoryAudience audience) async {
      TheaterProbe? probe;
      await tester.pumpWidget(ProviderScope(
        overrides: stageSoundOverrides(),
        // A fresh theater for each show.
        key: UniqueKey(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: TheaterScreen(
              script: script,
              language: 'en-US',
              images: const _NoImages(),
              audience: audience,
              onProbe: (p) => probe = p),
        ),
      ));
      // CI's emulators draw the graded stage at a few frames a second: wait by time.
      final clock = Stopwatch()..start();
      while (probe == null ||
          probe!.sceneIndex != 0 ||
          probe!.look.variants['lightning'] == null) {
        if (clock.elapsed > const Duration(seconds: 90)) {
          fail('the storm did not start within 90 s (${audience.id})');
        }
        await tester.pump(const Duration(milliseconds: 16));
      }
      // Let the opening pass and the clouds draw in, across several frames.
      final settle = Stopwatch()..start();
      while (settle.elapsed < const Duration(seconds: 4)) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final variants = probe!.look.variants;
      await binding.takeScreenshot('story-audience-stage-${audience.id}');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 300));
      return (lightning: variants['lightning'], clouds: variants['clouds']);
    }

    final little = await play(StoryAudience.little);
    expect(little.lightning, 'lightning.sheet');
    expect(little.clouds, 'clouds.rain');
    final child = await play(StoryAudience.child);
    expect(child.lightning, 'lightning.forked');
    expect(child.clouds, 'clouds.storm');
  });
}

const _fox = RoleId('fox');

/// One stormy scene that asks for the scary variants: the forked lightning and the storm clouds.
StoryScript _stormShow() => StoryScript(
      cast: const [
        CastMember(id: _fox, name: 'Fox', figure: FigureRef('fig-fox')),
      ],
      scenes: [
        Scene(
          id: 'storm',
          look: SceneLook(weather: const LookId('stormy'), variants: const {
            'lightning': LookId('lightning.forked'),
            'clouds': LookId('clouds.storm'),
          }),
          onStage: const [Placement(role: _fox, at: StagePoint(0.5, 0.85))],
          timeline: const [
            WaitStep(Duration(seconds: 8)),
            WaitStep(Duration(seconds: 8)),
          ],
        ),
      ],
    );

/// Images without bytes: the stage draws its placeholders.
class _NoImages implements TheaterImages {
  const _NoImages();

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
