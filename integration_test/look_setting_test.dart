// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/look_settings_screen.dart';
import 'package:kritzel_theater/app/look_start.dart';
import 'package:kritzel_theater/app/settings_screen.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/audience_prefs.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart'
    show stageSetLibraryProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/parent_gate.dart';
import 'support/quiet_hints.dart';
import 'support/start_app.dart';

/// Choosing the look on a real device with the real preferences (plan look-setting,
/// Acceptance). The only test that starts the app the way a new install starts: the look and
/// its memory read from the device's store, and the first-start question decided from an
/// empty library (`lib/app/look_start.dart`); every other test starts without a memory, so it
/// is never asked and never offered anything.
///
/// - First start → "Who is the app for?" → Teens → home is dark, and the maths question
///   asks for their stories (owner, 2026-12-29: the first start sets the look and the story
///   audience) → answered: the stories are for big kids and teens, no sheet → the app started
///   again: no question, still dark → Settings (parent gate) → Look → Kids → back on the hub
///   the kids' stories are offered → "Keep" → home is paper. Screenshots `look-first-start`,
///   `look-first-start-gate`, `look-home-teens`, `look-settings` and `look-home-kids`.
/// - First start → "For the little ones": their stories are set at once, without a question
///   → the AI settings show "For the little ones"; then the other way round: the story
///   audience changed to big kids and teens → back on the settings hub the matching look is
///   offered → "Change" → the app is dark.
/// - First start → "For grown-ups" → the app started again on the maths question: it is
///   asked again → left: the look stays, the stories stay for kids, and one line says so. Screenshot `look-first-start-kept`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  bool shows(Finder finder) => finder.evaluate().isNotEmpty;

  /// Pumps frames until [done] holds, by real time. Not `pumpAndSettle`: with the device's
  /// animations on a screen may never be still, and what is stored comes back through a
  /// platform channel that settling doesn't wait for.
  Future<void> until(WidgetTester tester, String what, bool Function() done,
      {Duration limit = const Duration(seconds: 40)}) async {
    final clock = Stopwatch()..start();
    while (!done()) {
      if (clock.elapsed > limit) fail('Waited $limit for $what.');
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// A moment for what just changed to finish (a sheet sliding in, a screen change).
  Future<void> calm(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Taps [finder] once it can be hit. Brought into view right before the tap: a screen
  /// that still loads (the AI settings read their state through platform channels) moves
  /// what is below, and a tap aimed a moment earlier would miss.
  Future<void> tapWhenThere(
      WidgetTester tester, Finder finder, String what) async {
    await until(tester, what, () => shows(finder));
    await calm(tester);
    final clock = Stopwatch()..start();
    while (true) {
      await tester.ensureVisible(finder);
      await tester.pump(const Duration(milliseconds: 100));
      if (shows(finder.hitTestable())) break;
      if (clock.elapsed > const Duration(seconds: 40)) {
        fail('Waited 40 s for $what in reach.');
      }
    }
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Waits (by real time) until [read] gives [wanted].
  Future<void> untilStored<T>(WidgetTester tester, String what,
      Future<T> Function() read, T wanted) async {
    final clock = Stopwatch()..start();
    while (
        await read() != wanted && clock.elapsed < const Duration(seconds: 20)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(await read(), wanted, reason: what);
  }

  Future<void> forgetLook() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().where((k) => k.startsWith('themes.'))) {
      await prefs.remove(key);
    }
  }

  final home = find.byKey(const ValueKey('library'));
  final question = find.byType(LookFirstStart);
  final offerAudience = find.byKey(const ValueKey('lookOfferAudience'));
  final offerLook = find.byKey(const ValueKey('lookOfferLook'));

  PresetId lookAt(WidgetTester tester, Finder finder) =>
      KritzelThemeScope.of(tester.element(finder)).preset.id;
  Brightness brightnessAt(WidgetTester tester, Finder finder) =>
      Theme.of(tester.element(finder)).brightness;

  /// A new install: nothing stored about the look, the default story audience, an empty
  /// library. Gives the overrides of that library; the device is left as it was found.
  Future<List<Override>> newInstall(WidgetTester tester) async {
    await forgetLook();
    addTearDown(forgetLook);
    final audience = AudiencePrefs();
    await audience.saveAudience(AiAudience.child);
    addTearDown(() => audience.saveAudience(AiAudience.child));
    final root = await Directory.systemTemp.createTemp('look_setting');
    addTearDown(() => root.delete(recursive: true));
    final library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => root));
    addTearDown(library.close);
    final stageSets = DriftStageSetLibrary(
        StoriesDatabase(NativeDatabase.memory()),
        () async => Directory('${root.path}/stories'));
    addTearDown(stageSets.close);
    final stories = DriftStoryLibrary(StoriesDatabase(NativeDatabase.memory()));
    addTearDown(stories.close);
    return [
      drawingLibraryProvider.overrideWithValue(library),
      stageSetLibraryProvider.overrideWithValue(stageSets),
      storyLibraryProvider.overrideWithValue(stories),
    ];
  }

  /// Starts the app as `runKritzelTheater` does for the look: the stored choice and memory,
  /// then the decision about the first-start question.
  Future<ProviderContainer> startApp(
      WidgetTester tester, List<Override> library) async {
    // the app that ran before is gone first, as after a real start
    await tester.pumpWidget(const SizedBox.shrink());
    final container = kritzelAppContainer(
        overrides: [...await lookStartOverrides(library), ...library]);
    addTearDown(container.dispose);
    await settleLookFirstStart(container);
    await pumpKritzelAppIn(tester, container);
    return container;
  }

  Future<void> openSettings(WidgetTester tester) async {
    await tapWhenThere(
        tester, find.byKey(const ValueKey('settings')), 'the settings button');
    await passParentGate(tester);
    await until(
        tester, 'the settings hub', () => shows(find.byType(SettingsScreen)));
    await calm(tester);
  }

  Future<void> back(WidgetTester tester, Finder gone, String what) async {
    await tester.binding.handlePopRoute();
    await until(tester, '$what closed', () => !shows(gone));
    await calm(tester);
  }

  testWidgets(
      'first start: Teens, home is dark; kept over a restart; Settings, Look, '
      'Kids: home is paper', (tester) async {
    final library = await newInstall(tester);
    await binding.convertFlutterSurfaceToImage();
    await startApp(tester, library);

    // the question, once, before home
    await until(tester, 'the first-start question', () => shows(question));
    expect(home, findsNothing);
    final teens = find.byKey(const ValueKey('lookPreset-teens'));
    // the cards come with the look's definitions, read from the app's files
    await until(tester, 'the four cards', () => shows(teens));
    for (final id in ['little', 'kids', 'teens', 'grown']) {
      expect(find.byKey(ValueKey('lookPreset-$id'), skipOffstage: false),
          findsOneWidget);
    }
    expect(lookAt(tester, question), PresetId.kids);
    await until(tester, 'the four logos',
        () => find.byType(DrawnLogo).evaluate().length == 4);
    await calm(tester);
    await binding.takeScreenshot('look-first-start');

    await tapWhenThere(tester, teens, 'the teens\' card');
    await until(tester, 'the home', () => shows(home));
    expect(question, findsNothing);
    expect(lookAt(tester, home), PresetId.teens);
    expect(brightnessAt(tester, home), Brightness.dark);
    // the first start sets the story audience too: for big kids and teens after the maths
    // question, and nothing is written before it
    final gate = find.byType(ParentGateDialog);
    await until(tester, 'the maths question', () => shows(gate));
    await calm(tester);
    expect(offerAudience, findsNothing);
    expect((await AudiencePrefs().rules()).audience, AiAudience.child);
    await binding.takeScreenshot('look-first-start-gate');
    await passParentGate(tester);
    await until(tester, 'the maths question closed', () => !shows(gate));
    await untilStored(tester, 'the story audience is stored',
        () async => (await AudiencePrefs().rules()).audience, AiAudience.teen);
    await calm(tester);
    // no sheet after the first start
    expect(offerAudience, findsNothing);
    expect(lookAt(tester, home), PresetId.teens);
    await binding.takeScreenshot('look-home-teens');
    final prefs = await SharedPreferences.getInstance();
    await untilStored(tester, 'the look is stored',
        () async => prefs.getString('themes.preset'), 'teens');
    await untilStored(tester, 'the question is answered',
        () async => prefs.getBool('themes.firstStartDone'), true);

    // the next start: no question, the look as it was picked
    await startApp(tester, library);
    await until(tester, 'the home after a restart', () => shows(home));
    await calm(tester);
    expect(question, findsNothing);
    expect(offerAudience, findsNothing);
    expect(lookAt(tester, home), PresetId.teens);
    expect(brightnessAt(tester, home), Brightness.dark);

    // Settings (parent gate) → Look → Kids
    await openSettings(tester);
    await tapWhenThere(
        tester, find.byKey(const ValueKey('settingsLook')), 'the entry Look');
    final look = find.byType(LookSettingsScreen);
    await until(tester, 'the look settings', () => shows(look));
    await calm(tester);
    expect(brightnessAt(tester, look), Brightness.dark);
    await binding.takeScreenshot('look-settings');
    await tapWhenThere(tester, find.byKey(const ValueKey('lookPreset-kids')),
        'the kids\' card');
    await until(tester, 'the kids\' look on the open screen',
        () => lookAt(tester, look) == PresetId.kids);
    expect(brightnessAt(tester, look), Brightness.light);
    await back(tester, look, 'the look settings');
    // in the settings the two stay apart: the kids' stories are offered, and kept as they
    // are
    await tapWhenThere(tester, find.byKey(const ValueKey('lookOfferKeep')),
        'the offer\'s "Keep"');
    await until(tester, 'the offer closed', () => !shows(offerAudience));
    await calm(tester);
    expect((await AudiencePrefs().rules()).audience, AiAudience.teen);
    await back(tester, find.byType(SettingsScreen), 'the settings');
    await until(tester, 'the home', () => shows(home.hitTestable()));
    expect(lookAt(tester, home), PresetId.kids);
    expect(brightnessAt(tester, home), Brightness.light);
    expect(Theme.of(tester.element(home)).scaffoldBackgroundColor,
        const Color(0xFFFBF8EF));
    await binding.takeScreenshot('look-home-kids');
    await untilStored(tester, 'the look is stored',
        () async => prefs.getString('themes.preset'), 'kids');
  });

  testWidgets(
      'first start: the little ones, their stories set at once: the AI '
      'settings show them; a changed story audience offers its look',
      (tester) async {
    final library = await newInstall(tester);
    final audience = AudiencePrefs();
    await startApp(tester, library);

    await tapWhenThere(tester, find.byKey(const ValueKey('lookPreset-little')),
        'the little ones\' card');
    await until(tester, 'the home', () => shows(home));
    expect(lookAt(tester, home), PresetId.little);
    // written through a platform channel: wait for the stored value, then for the screen
    await untilStored(tester, 'the story audience is stored',
        () async => (await audience.rules()).audience, AiAudience.little);
    await calm(tester);
    // no sheet and no maths question on the way
    expect(offerAudience, findsNothing);
    expect(find.byType(ParentGateDialog), findsNothing);

    // Settings → AI: "For the little ones" is the chosen one
    await openSettings(tester);
    await tapWhenThere(
        tester, find.byKey(const ValueKey('settingsAi')), 'the entry AI');
    final card = find.byKey(const ValueKey('aiAudience'));
    await until(tester, 'the audience card',
        () => shows(find.byKey(const ValueKey('aiAudience-little'))));
    String? selected() => tester
        .widget<RadioGroup<String>>(find.descendant(
            of: card, matching: find.byType(RadioGroup<String>)))
        .groupValue;
    await until(tester, 'the little ones chosen', () => selected() == 'little');

    // the other way round: the story audience changed, its look offered on the hub
    // once the AI settings stand still (their cards arrive one by one)
    await calm(tester);
    await calm(tester);
    await tapWhenThere(tester, find.byKey(const ValueKey('aiAudience-teen')),
        'the choice for big kids and teens');
    await untilStored(tester, 'the story audience is stored',
        () async => (await audience.rules()).audience, AiAudience.teen);
    await until(
        tester, 'big kids and teens chosen', () => selected() == 'teen');
    expect(offerLook, findsNothing);
    await back(tester, find.byType(AiSettingsScreen), 'the AI settings');
    await tapWhenThere(tester, find.byKey(const ValueKey('lookOfferYes')),
        'the offer\'s "Change"');
    await until(tester, 'the offer closed', () => !shows(offerLook));
    await calm(tester);
    final hub = find.byType(SettingsScreen);
    expect(lookAt(tester, hub), PresetId.teens);
    expect(brightnessAt(tester, hub), Brightness.dark);
    // the look changed nothing about the stories
    expect((await audience.rules()).audience, AiAudience.teen);
    expect(offerAudience, findsNothing);
  });

  testWidgets(
      'first start: grown-ups, the maths question left: the look stays, the '
      'stories stay for kids, one line says so', (tester) async {
    final library = await newInstall(tester);
    final audience = AudiencePrefs();
    await binding.convertFlutterSurfaceToImage();
    await startApp(tester, library);

    await tapWhenThere(tester, find.byKey(const ValueKey('lookPreset-grown')),
        'the grown-ups\' card');
    await until(tester, 'the home', () => shows(home));
    final gate = find.byType(ParentGateDialog);
    await until(tester, 'the maths question', () => shows(gate));
    await calm(tester);
    // the app closed on the question: the next start asks it again (the pick stays noted)
    final prefs = await SharedPreferences.getInstance();
    await untilStored(tester, 'the pick is noted',
        () async => prefs.getString('themes.firstStartLook'), 'grown');
    await startApp(tester, library);
    await until(tester, 'the home after a restart', () => shows(home));
    expect(question, findsNothing);
    await until(tester, 'the maths question again', () => shows(gate));
    await calm(tester);
    expect((await audience.rules()).audience, AiAudience.child);
    await tester.binding.handlePopRoute();
    await until(tester, 'the maths question closed', () => !shows(gate));
    final kept = find.byKey(const ValueKey('lookFirstStartAudienceKept'));
    await until(tester, 'the line that says so', () => shows(kept));
    await calm(tester);
    await binding.takeScreenshot('look-first-start-kept');
    expect(lookAt(tester, home), PresetId.grown);
    expect(offerAudience, findsNothing);
    expect((await audience.rules()).audience, AiAudience.child);
    await untilStored(tester, 'the pick is settled',
        () async => prefs.getString('themes.firstStartLook'), null);
    await untilStored(tester, 'the look is stored',
        () async => prefs.getString('themes.preset'), 'grown');
    await untilStored(tester, 'the question is answered',
        () async => prefs.getBool('themes.firstStartDone'), true);
    // nothing arrives late either
    await calm(tester);
    expect((await audience.rules()).audience, AiAudience.child);
  });
}
