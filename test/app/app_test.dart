// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/app/library_home_screen.dart';
import 'package:kritzel_theater/app/one_tap_wiring.dart';
import 'package:kritzel_theater/app/settings_screen.dart';
import 'package:kritzel_theater/app/sound_and_speech_screen.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show stageSetLibraryProvider;
import 'package:kritzel_theater/features/stories/stories.dart'
    show StoriesTab, storyLibraryProvider;
import 'package:kritzel_theater/features/stories/one_tap/one_tap.dart'
    show CreateStoryScreen;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/carry_on.dart';
import '../support/finding.dart';
import '../support/real_io.dart';
import '../support/parent_gate.dart';
import '../support/stage_sound.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  Future<void> pumpApp(WidgetTester tester,
      {required Size size,
      Locale? locale,
      List<Override> overrides = const []}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (locale != null) {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    }
    // The theater locks the orientation and the system UI through this channel.
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(ProviderScope(overrides: [
      // The theater opened from the app: its sound as lib/main.dart wires it.
      ...stageSoundOverrides(),
      // "Carry on" is tested with libraries in carry_on_test.dart.
      ...nothingToCarryOn(),
      ...overrides,
    ], child: const KritzelTheaterApp()));
    await tester.pumpAndSettle();
  }

  testWidgets('start screen shows the app name on a phone', (tester) async {
    await pumpApp(tester, size: const Size(390, 844));
    expect(find.bySemanticsLabel('Kritzel-Theater'), findsOneWidget);
    expect(find.text('Turn pictures into stories.'), findsOneWidget);
  });

  testWidgets('start screen works on a tablet in landscape', (tester) async {
    await pumpApp(tester, size: const Size(1366, 1024));
    expect(find.bySemanticsLabel('Kritzel-Theater'), findsOneWidget);
  });

  testWidgets('start screen is German for a German device', (tester) async {
    await pumpApp(tester,
        size: const Size(390, 844), locale: const Locale('de'));
    expect(find.text('Aus Bildern werden Geschichten.'), findsOneWidget);
    expect(find.byTooltip('Hinweis noch mal hören'), findsOneWidget);
  });

  for (final (size, label) in const [
    (Size(390, 844), 'phone'),
    (Size(1366, 1024), 'tablet'),
  ]) {
    testWidgets('the sample button opens the theater on a $label',
        (tester) async {
      // An empty story library: the sample pack isn't installed.
      final stories =
          DriftStoryLibrary(StoriesDatabase(NativeDatabase.memory()));
      addTearDown(stories.close);
      await pumpApp(tester,
          size: size,
          overrides: [storyLibraryProvider.overrideWithValue(stories)]);
      final button = actionSaying('Play the sample show');
      expect(button, findsOneWidget);
      await tester.ensureVisible(button);
      await tester.pump();
      expect(
          tester.getSize(find.byKey(const ValueKey('playSampleShow'))).height,
          greaterThanOrEqualTo(48));
      await tester.tap(button);
      // Without the sample story in the library it plays the built-in show; looking for the
      // sample story is real I/O.
      await pumpUntilRealIo(
          tester, () => find.byType(TheaterScreen).evaluate().isNotEmpty,
          what: 'the theater');
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(TheaterScreen), findsOneWidget);

      // The device voice isn't available in widget tests; close at once.
      await tester.tap(find.byKey(const ValueKey('close')));
      await tester.pumpAndSettle();
      expect(find.byType(TheaterScreen), findsNothing);
      // Let the voice's setup timeout (no engine in widget tests) run out.
      await tester.pump(const Duration(seconds: 11));
    });
  }

  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    testWidgets('scan and library buttons are big on a $label', (tester) async {
      await pumpApp(tester, size: size);
      for (final key in ['scanDrawing', 'library']) {
        final button = find.byKey(ValueKey(key));
        await tester.ensureVisible(button);
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      }
      expect(actionSaying('Scan a picture'), findsOneWidget);
      expect(actionSaying('Library'), findsOneWidget);
      // The home's spoken hint (plan screen-hints), a big enough button.
      final hint = find.byKey(const ValueKey('hint-home'));
      expect(tester.getSize(hint).height, greaterThanOrEqualTo(48));
      expect(find.byTooltip('Hear the hint again'), findsOneWidget);
    });
  }

  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(1024, 1366), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    testWidgets('the library button opens the library on Stories on a $label',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => Directory.systemTemp),
      );
      addTearDown(library.close);
      // The library opens on Stories.
      final stories =
          DriftStoryLibrary(StoriesDatabase(NativeDatabase.memory()));
      addTearDown(stories.close);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          drawingLibraryProvider.overrideWithValue(library),
          storyLibraryProvider.overrideWithValue(stories),
        ],
        child: const KritzelTheaterApp(),
      ));
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('library'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await settleRealIo(tester, quietRounds: 10);
      expect(find.byType(LibraryHomeScreen), findsOneWidget);
      expect(find.byType(StoriesTab), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('libraryTab-figures')));
      await settleRealIo(tester, quietRounds: 10);
      expect(find.byType(FiguresTab), findsOneWidget);
      expect(find.byKey(const ValueKey('libraryNoFigures')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  // The home's order (plan one-tap-story, Decision 13): "Play a story" and "Create a story" on
  // top, the sample show at the bottom.
  for (final (i, (size, label)) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(1024, 1366), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ].indexed) {
    final german = i.isOdd;
    testWidgets(
        'the home: play and create on top, the sample show at the bottom on a '
        '$label${german ? ' (German)' : ''}', (tester) async {
      await pumpApp(tester,
          size: size, locale: german ? const Locale('de') : null);
      // The three main actions (plan design-home-library), then the two smaller ways in.
      const order = [
        'homePlayStory',
        'homeCreateStory',
        'library',
        'scanDrawing'
      ];
      Rect rect(String key) => tester.getRect(find.byKey(ValueKey(key)));
      for (var k = 1; k < order.length; k++) {
        expect(rect(order[k - 1]).bottom, lessThanOrEqualTo(rect(order[k]).top),
            reason: order[k]);
      }
      expect(rect('scanDrawing').bottom,
          lessThanOrEqualTo(rect('playSampleShow').top));
      for (final key in [...order, 'playSampleShow']) {
        final button = find.byKey(ValueKey(key));
        await tester.ensureVisible(button);
        expect(
            tester.getSize(button).height,
            greaterThanOrEqualTo(
                key.startsWith('home') || key == 'library' ? 64 : 48));
      }
      expect(actionSaying(german ? 'Geschichte abspielen' : 'Play a story'),
          findsOneWidget);
      expect(actionSaying(german ? 'Geschichte erstellen' : 'Create a story'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    testWidgets('"Play a story" opens the library on Stories on a $label',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final stories =
          DriftStoryLibrary(StoriesDatabase(NativeDatabase.memory()));
      addTearDown(stories.close);
      await pumpApp(tester,
          size: size,
          overrides: [storyLibraryProvider.overrideWithValue(stories)]);
      await tester.tap(find.byKey(const ValueKey('homePlayStory')));
      await settleRealIo(tester, quietRounds: 10);
      expect(find.byType(LibraryHomeScreen), findsOneWidget);
      expect(find.byType(StoriesTab), findsOneWidget);
      expect(find.byType(FiguresTab), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('"Create a story" opens the chooser on a $label',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      // The chooser asks the drawings whether there are figures (the idea way needs some).
      final library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => Directory.systemTemp),
      );
      addTearDown(library.close);
      // … and the stage sets whether there is one ("From a stage set" needs one).
      final stageSets = DriftStageSetLibrary(
          StoriesDatabase(NativeDatabase.memory()),
          () async => Directory.systemTemp);
      addTearDown(stageSets.close);
      await pumpApp(tester, size: size, overrides: [
        drawingLibraryProvider.overrideWithValue(library),
        stageSetLibraryProvider.overrideWithValue(stageSets),
        // As `appOverrides()` wires it: without the pick door the way is not offered.
        ...oneTapOverrides(),
      ]);
      await tester.tap(find.byKey(const ValueKey('homeCreateStory')));
      await settleRealIo(tester, quietRounds: 10);
      expect(find.byType(CreateStoryScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('createFromPicture')), findsOneWidget);
      expect(find.byKey(const ValueKey('createFromIdea-disabled')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('createFromLibrary')), findsOneWidget);
      // The fourth way, wired by the app (plan one-tap-from-anywhere): no stage set yet.
      await tester.scrollUntilVisible(
          find.byKey(const ValueKey('createFromStageSet')), 100,
          scrollable: find
              .descendant(
                  of: find.byKey(const ValueKey('createStoryWays')),
                  matching: find.byType(Scrollable))
              .first);
      expect(find.byKey(const ValueKey('createFromStageSet-disabled')),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the sample button is German for a German device',
      (tester) async {
    await pumpApp(tester,
        size: const Size(390, 844), locale: const Locale('de'));
    expect(actionSaying('Beispiel-Theater abspielen'), findsOneWidget);
  });

  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(820, 1180), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    testWidgets(
        'the settings button opens the hub and the theater settings on a $label',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      // A text-to-speech engine without voices (unanswered platform calls never complete in
      // fake time).
      const tts = MethodChannel('flutter_tts');
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(tts, (_) async => null);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(tts, null));
      await pumpApp(tester, size: size);
      final button = find.byKey(const ValueKey('settings'));
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      expect(actionSaying('Settings'), findsOneWidget);
      // It doesn't cover the start buttons.
      for (final key in ['playSampleShow', 'scanDrawing', 'library']) {
        expect(
            tester
                .getRect(button)
                .overlaps(tester.getRect(find.byKey(ValueKey(key)))),
            isFalse);
      }

      // Behind the parent gate: a wrong answer does nothing, the right one opens them.
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
      await answerParentGate(tester, parentGateOf(tester).question.answer + 1);
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsNothing);
      await passParentGate(tester);
      // The hub: stage, sound and speech, and AI.
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('settingsAi')), findsOneWidget);
      expect(find.byKey(const ValueKey('settingsStage')), findsOneWidget);
      await tester
          .ensureVisible(find.byKey(const ValueKey('settingsSoundAndSpeech')));
      await tester.tap(find.byKey(const ValueKey('settingsSoundAndSpeech')));
      await tester.pumpAndSettle();
      expect(find.byType(SoundAndSpeechScreen), findsOneWidget);
      // No voices: only "Automatic" per language.
      expect(find.text('Automatic: best voice'), findsNWidgets(2));
      expect(tester.takeException(), isNull);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(SoundAndSpeechScreen), findsNothing);
      expect(find.byType(SettingsScreen), findsOneWidget);
    });
  }
}
