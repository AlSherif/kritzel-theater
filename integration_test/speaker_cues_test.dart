// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption_style.dart';
import 'package:kritzel_theater/features/theater/stage/data/stage_preferences.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart';
import 'package:kritzel_theater/features/theater/captions/presentation/caption_overlay.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'support/quiet_hints.dart';
import 'support/start_app.dart';
import 'support/parent_gate.dart';
import 'support/look_finders.dart';
import 'support/tapping.dart';
import 'support/stage_orientation.dart' show takeStageScreenshot;

/// Speaker cues on a real device (iOS simulator, Android emulator), in English: open the stage
/// settings ("Stage") through the parent gate, pick glow + speech bubble, play the sample show and freeze it
/// on a role line (screenshot `cue-glow-bubble-en`) and on a narrator line (`cue-narrator-en`);
/// then pick spotlight + band and freeze the next show on a role line with two figures on stage
/// (`cue-spotlight-en`), with the effects look "Crayon" over the sample show's paper style (plan
/// script-author, Decision 14) and "Weather looks: off" (plan scene-looks, Decision 6: the
/// stage still plays its scene looks, untinted). The settings are reset to the defaults
/// afterwards.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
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
      await StagePreferences()
          .setEffectsLook(StagePreferences.defaultEffectsLook);
      await StagePreferences()
          .setWeatherLooks(StagePreferences.defaultWeatherLooks);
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
    final start = find.byKey(const ValueKey('playSampleShow'));

    Future<void> openSettings() async {
      await tapWhenFree(tester, find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();
      // The parent gate: answer its question.
      await passParentGate(tester);
      // The settings hub, then the stage settings.
      await waitFor('settings hub',
          () => shows(find.byKey(const ValueKey('settingsStage'))),
          limit: const Duration(seconds: 10));
      await tester.pumpAndSettle();
      await tapWhenFree(tester, find.byKey(const ValueKey('settingsStage')));
      await waitFor('stage settings',
          () => shows(find.byKey(const ValueKey('stageSettingsList'))),
          limit: const Duration(seconds: 30));
      expect(shown(l10n.settingsStage), findsWidgets);
    }

    Future<void> pick(SpeakerCueStyle cue, CaptionStyle caption,
        {EffectsLook? look,
        WeatherLooks? weatherLooks,
        CaptionBackground? background}) async {
      for (final key in [
        'cue-${cue.name}',
        'caption-${caption.name}',
        if (background != null) 'captionBackground-${background.name}',
        if (look != null) 'effectsLook-${look.name}',
        if (weatherLooks != null) 'weatherLooks-${weatherLooks.name}',
      ]) {
        final tile = find.byKey(ValueKey(key));
        await tapWhenFree(tester, tile, settles: false);
        await tester.pump(const Duration(milliseconds: 300));
      }
      // Let the save land (it is queued behind the tap).
      await tester.pump(const Duration(milliseconds: 500));
      expect(await StagePreferences().cueStyle(), cue);
      expect(await StagePreferences().captionStyle(), caption);
      if (look != null) expect(await StagePreferences().effectsLook(), look);
      if (background != null) {
        expect(await StagePreferences().captionBackground(), background);
      }
      if (weatherLooks != null) {
        expect(await StagePreferences().weatherLooks(), weatherLooks);
      }
      report('picked ${cue.name} + ${caption.name}'
          '${look == null ? '' : ' + ${look.name}'}'
          '${weatherLooks == null ? '' : ' + weather looks ${weatherLooks.name}'}');
    }

    Future<void> backToStart() async {
      // Stage settings → settings hub → start screen.
      await goBack(tester);
      await waitFor('settings hub',
          () => !shows(find.byKey(const ValueKey('stageSettingsList'))),
          limit: const Duration(seconds: 10));
      await tester.pumpAndSettle();
      await goBack(tester);
      await waitFor('start screen', () => shows(start),
          limit: const Duration(seconds: 10));
      await tester.pumpAndSettle();
    }

    Future<TheaterProbe> playSampleShow() async {
      // After a show an iOS phone stays in landscape, where the button is below the fold.
      await tapWhenFree(tester, start);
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

    /// Freezes the show once [line] has held for 20 frames or 0.6 s (the cue faded in), takes the
    /// screenshot [name] and lets the show go on. Returns the cue and whether a speech bubble
    /// showed at that moment: pausing stops the stage, not the timeline (the voice and its
    /// caption go on), so on a slow device the line may be over once the screenshot is taken.
    Future<
            ({
              ({RoleId? role, SpeakerCueStyle style}) cue,
              bool bubble,
              CaptionLayout? caption
            })>
        freezeOn(
            TheaterProbe game,
            String name,
            bool Function(({RoleId? role, SpeakerCueStyle style}) cue)
                line) async {
      var frames = 0;
      final held = Stopwatch();
      var paused = false;
      ({RoleId? role, SpeakerCueStyle style})? frozen;
      var bubble = false;
      CaptionLayout? caption;
      game.pauseWhen((probe) {
        final cue = probe.speakerCue;
        if (cue != null && line(cue)) {
          frames++;
          held.start();
        } else {
          frames = 0;
          held
            ..stop()
            ..reset();
        }
        // Held for 20 frames, or for 0.6 s over at least three frames on a slow device (CI's
        // software-rendered emulators draw a graded stage at a few frames a second).
        if (frames < 20 &&
            (frames < 3 || held.elapsed < const Duration(milliseconds: 600))) {
          return false;
        }
        frozen = cue;
        bubble = shows(find.byKey(const ValueKey('speechBubble')));
        caption = probe.captionLayout;
        return true;
      }).then((_) => paused = true);
      await waitFor('line for $name', () => paused,
          step: const Duration(milliseconds: 50));
      await tester.pump();
      await takeStageScreenshot(
          binding, tester, '$name-${locale.languageCode}');
      report('$name: $frozen, bubble $bubble, caption ${caption?.plate} '
          'lines ${caption?.lines} page ${caption?.page}/${caption?.pages} '
          '${caption?.tone.name} fill ${caption?.fill} ${caption?.spot?.name}');
      game.resume();
      return (cue: frozen!, bubble: bubble, caption: caption);
    }

    Future<void> closeShow() async {
      await tapWhenFree(tester, find.byKey(const ValueKey('close')),
          settles: false);
      await waitFor('start screen', () => !shows(find.byType(TheaterScreen)),
          limit: const Duration(seconds: 10));
      await tester.pumpAndSettle();
    }

    await pumpKritzelApp(tester);
    await tester.pumpAndSettle();

    // Glow + speech bubble.
    await openSettings();
    await pick(SpeakerCueStyle.glow, CaptionStyle.bubble);
    await backToStart();
    var game = await playSampleShow();
    // The show plays the theater's scene looks (the bundled definitions).
    final firstGame = game;
    await waitFor('scene looks', () => firstGame.look.defined,
        limit: const Duration(seconds: 10));
    final glow = await freezeOn(
        game,
        'cue-glow-bubble',
        (cue) =>
            cue.role != null &&
            shows(find.byKey(const ValueKey('speechBubble'))));
    expect(glow.cue.style, SpeakerCueStyle.glow);
    expect(glow.bubble, isTrue);
    // The caption as the rules lay it out (plan design-settings-theater, T4e): a bubble has a
    // place beside its speaker, lies whole on the screen, has at most three lines and the
    // soft fill; a caption that was already gone when the stage froze is not judged.
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    bool onScreen(Rect plate) =>
        plate.left >= -0.5 &&
        plate.top >= -0.5 &&
        plate.right <= screen.width + 0.5 &&
        plate.bottom <= screen.height + 0.5;
    if (glow.caption case final bubble?) {
      expect(bubble.spot, isNotNull);
      expect(bubble.lines, lessThanOrEqualTo(3));
      expect(onScreen(bubble.plate), isTrue, reason: '${bubble.plate}');
      expect(bubble.fill, inInclusiveRange(0.55, 0.75));
    }
    final narrator =
        await freezeOn(game, 'cue-narrator', (cue) => cue.role == null);
    // The narrator always uses the band.
    expect(narrator.bubble, isFalse);
    if (narrator.caption case final subtitle?) {
      expect(subtitle.spot, isNull);
      expect(subtitle.lines, lessThanOrEqualTo(2));
      expect(onScreen(subtitle.plate), isTrue, reason: '${subtitle.plate}');
      // as wide as its text, at most 20 units (a unit: 5 % of the stage's height) and its
      // padding
      final unit = StageGeometry.stageBox(screen).height * 0.05;
      expect(
          subtitle.plate.width, lessThanOrEqualTo(20 * 1.3 * unit + 2 * unit));
    }
    await closeShow();

    // Spotlight + band: the fox's invitation, with the hedgehog on the meadow.
    await openSettings();
    await pick(SpeakerCueStyle.spotlight, CaptionStyle.band,
        look: EffectsLook.crayon,
        weatherLooks: WeatherLooks.off,
        background: CaptionBackground.textOnly);
    await backToStart();
    game = await playSampleShow();
    final shownGame = game;
    await waitFor(
        'crayon effects', () => shownGame.effectsStyle == StoryStyle.crayon,
        limit: const Duration(seconds: 10));
    await waitFor('scene looks', () => shownGame.look.defined,
        limit: const Duration(seconds: 10));
    expect(shownGame.look.graded, isFalse);
    report('weather looks off: ${shownGame.look}');
    final spotlight = await freezeOn(
        game,
        'cue-spotlight',
        (cue) =>
            cue.role != null &&
            shows(find.textContaining('Will you come', findRichText: true)));
    expect(spotlight.cue.style, SpeakerCueStyle.spotlight);
    expect(spotlight.bubble, isFalse);
    // "Text only": no plate under the letters.
    if (spotlight.caption case final textOnly?) {
      expect(textOnly.fill, 0);
      expect(textOnly.lines, lessThanOrEqualTo(2));
    }
    await closeShow();

    expect(start, findsOneWidget);
  });
}
