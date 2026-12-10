// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/data/stage_preferences.dart';
import 'package:kritzel_theater/features/theater/domain/stage_style.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

/// Speaker cues on a real device (iOS simulator, Android emulator), in English: open the theater
/// settings through the parent gate, pick glow + speech bubble, play the sample show and freeze it
/// on a role line (screenshot `cue-glow-bubble-en`) and on a narrator line (`cue-narrator-en`);
/// then pick spotlight + band and freeze the next show on a role line with two figures on stage
/// (`cue-spotlight-en`). The settings are reset to the defaults afterwards.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // The Flame stages (show and settings preview) animate continuously: show every frame.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  final summary = <String>[];
  void report(String line) {
    summary.add(line);
    binding.reportData = {...?binding.reportData, 'summary': summary};
  }

  testWidgets('glow + bubble, the narrator, then spotlight + band',
      (tester) async {
    const locale = Locale('en');
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final l10n = lookupAppLocalizations(locale);
    // Leave the device as other tests expect it: the default styles.
    addTearDown(() async {
      await StagePreferences().setCueStyle(StagePreferences.defaultCueStyle);
      await StagePreferences()
          .setCaptionStyle(StagePreferences.defaultCaptionStyle);
    });

    // Android can only capture the Flutter surface after converting it to an image; once per
    // test (a no-op on iOS). Never pumpAndSettle while a stage runs: it never settles.
    await binding.convertFlutterSurfaceToImage();

    /// Pumps live frames until [found] is true; fails after [limit].
    Future<Duration> waitFor(String what, bool Function() found,
        {Duration limit = const Duration(minutes: 3),
        Duration step = const Duration(milliseconds: 200)}) async {
      final clock = Stopwatch()..start();
      while (!found()) {
        if (clock.elapsed > limit) fail('$what: not within $limit');
        await tester.pump(step);
      }
      return clock.elapsed;
    }

    bool shows(Finder finder) => finder.evaluate().isNotEmpty;
    final start = find.text(l10n.playSampleShow);

    Future<void> openSettings() async {
      await tester.tap(find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();
      // The parent gate: hold the button for 2 seconds.
      final hold = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('parentGateHold'))));
      for (var i = 0; i < 22; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await hold.up();
      await waitFor('theater settings',
          () => shows(find.byKey(const ValueKey('voiceSettingsList'))),
          limit: const Duration(seconds: 30));
    }

    Future<void> pick(SpeakerCueStyle cue, CaptionStyle caption) async {
      for (final key in ['cue-${cue.name}', 'caption-${caption.name}']) {
        final tile = find.byKey(ValueKey(key));
        await tester.ensureVisible(tile);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(tile);
        await tester.pump(const Duration(milliseconds: 300));
      }
      // Let the save land (it is queued behind the tap).
      await tester.pump(const Duration(milliseconds: 500));
      expect(await StagePreferences().cueStyle(), cue);
      expect(await StagePreferences().captionStyle(), caption);
      report('picked ${cue.name} + ${caption.name}');
    }

    Future<void> backToStart() async {
      await tester.pageBack();
      await waitFor('start screen', () => shows(start),
          limit: const Duration(seconds: 10));
      await tester.pumpAndSettle();
    }

    Future<TheaterProbe> playSampleShow() async {
      await tester.tap(start);
      await waitFor('theater', () => shows(find.byType(TheaterScreen)),
          limit: const Duration(seconds: 10));
      TheaterProbe? probe;
      await waitFor('stage loaded', () {
        probe =
            TheaterScreen.probeOf(tester.element(find.byType(TheaterScreen)));
        return probe != null;
      }, limit: const Duration(seconds: 30));
      return probe!;
    }

    /// Freezes the show once [line] has held for 20 frames (the cue faded in), takes the
    /// screenshot [name] and lets the show go on.
    Future<void> freezeOn(TheaterProbe game, String name,
        bool Function(({RoleId? role, SpeakerCueStyle style}) cue) line) async {
      var frames = 0;
      var paused = false;
      game.pauseWhen((probe) {
        final cue = probe.speakerCue;
        frames = cue != null && line(cue) ? frames + 1 : 0;
        return frames >= 20;
      }).then((_) => paused = true);
      await waitFor('line for $name', () => paused,
          step: const Duration(milliseconds: 50));
      await tester.pump();
      await binding.takeScreenshot('$name-${locale.languageCode}');
      report('$name: ${game.speakerCue}');
      game.resume();
    }

    Future<void> closeShow() async {
      await tester.tap(find.byKey(const ValueKey('close')));
      await waitFor('start screen', () => !shows(find.byType(TheaterScreen)),
          limit: const Duration(seconds: 10));
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(const KritzelTheaterApp());
    await tester.pumpAndSettle();

    // Glow + speech bubble.
    await openSettings();
    await pick(SpeakerCueStyle.glow, CaptionStyle.bubble);
    await backToStart();
    var game = await playSampleShow();
    await freezeOn(
        game,
        'cue-glow-bubble',
        (cue) =>
            cue.role != null &&
            shows(find.byKey(const ValueKey('speechBubble'))));
    expect(game.speakerCue?.style, SpeakerCueStyle.glow);
    await freezeOn(game, 'cue-narrator', (cue) => cue.role == null);
    // The narrator always uses the band.
    expect(shows(find.byKey(const ValueKey('speechBubble'))), isFalse);
    await closeShow();

    // Spotlight + band: the fox's invitation, with the hedgehog on the meadow.
    await openSettings();
    await pick(SpeakerCueStyle.spotlight, CaptionStyle.band);
    await backToStart();
    game = await playSampleShow();
    await freezeOn(
        game,
        'cue-spotlight',
        (cue) =>
            cue.role != null &&
            shows(find.textContaining('Will you come', findRichText: true)));
    expect(game.speakerCue?.style, SpeakerCueStyle.spotlight);
    expect(shows(find.byKey(const ValueKey('speechBubble'))), isFalse);
    await closeShow();
    expect(start, findsOneWidget);
  });
}
