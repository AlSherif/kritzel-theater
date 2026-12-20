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
import 'package:kritzel_theater/app/settings_screen.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/audio/audio.dart'
    show VoiceSettingsScreen;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart'
    show storyLibraryProvider;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/real_io.dart';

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
    await tester.pumpWidget(
        ProviderScope(overrides: overrides, child: const KritzelTheaterApp()));
    await tester.pumpAndSettle();
  }

  testWidgets('start screen shows the app name on a phone', (tester) async {
    await pumpApp(tester, size: const Size(390, 844));
    expect(find.text('Kritzel-Theater'), findsOneWidget);
    expect(find.text('Turn pictures into stories.'), findsOneWidget);
  });

  testWidgets('start screen works on a tablet in landscape', (tester) async {
    await pumpApp(tester, size: const Size(1366, 1024));
    expect(find.text('Kritzel-Theater'), findsOneWidget);
  });

  testWidgets('start screen is German for a German device', (tester) async {
    await pumpApp(tester,
        size: const Size(390, 844), locale: const Locale('de'));
    expect(find.text('Aus Bildern werden Geschichten.'), findsOneWidget);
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
      final button = find.text('Play the sample show');
      expect(button, findsOneWidget);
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
      expect(find.text('Scan a picture'), findsOneWidget);
      expect(find.text('Library'), findsOneWidget);
    });
  }

  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(1024, 1366), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    testWidgets('the library button opens the library on Figures on a $label',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => Directory.systemTemp),
      );
      addTearDown(library.close);
      await tester.pumpWidget(ProviderScope(
        overrides: [drawingLibraryProvider.overrideWithValue(library)],
        child: const KritzelTheaterApp(),
      ));
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('library'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await settleRealIo(tester, quietRounds: 10);
      expect(find.byType(LibraryHomeScreen), findsOneWidget);
      expect(find.byType(FiguresTab), findsOneWidget);
      expect(find.byKey(const ValueKey('libraryNoFigures')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the sample button is German for a German device',
      (tester) async {
    await pumpApp(tester,
        size: const Size(390, 844), locale: const Locale('de'));
    expect(find.text('Beispiel-Theater abspielen'), findsOneWidget);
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
      expect(find.byTooltip('Settings'), findsOneWidget);
      // It doesn't cover the start buttons.
      for (final key in ['playSampleShow', 'scanDrawing', 'library']) {
        expect(
            tester
                .getRect(button)
                .overlaps(tester.getRect(find.byKey(ValueKey(key)))),
            isFalse);
      }

      // Behind the parent gate: a short press does nothing, holding 2 s opens them.
      await tester.tap(button);
      await tester.pumpAndSettle();
      final hold = find.byKey(const ValueKey('parentGateHold'));
      expect(hold, findsOneWidget);
      await tester.tap(hold);
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsNothing);
      final gesture = await tester.startGesture(tester.getCenter(hold));
      for (var i = 0; i < 22; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      // The hub: stage, voices and AI.
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('settingsAi')), findsOneWidget);
      expect(find.byKey(const ValueKey('settingsStage')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('settingsVoices')));
      await tester.tap(find.byKey(const ValueKey('settingsVoices')));
      await tester.pumpAndSettle();
      expect(find.byType(VoiceSettingsScreen), findsOneWidget);
      // No voices: only "Automatic" per language.
      expect(find.text('Automatic: best voice'), findsNWidgets(2));
      expect(tester.takeException(), isNull);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(VoiceSettingsScreen), findsNothing);
      expect(find.byType(SettingsScreen), findsOneWidget);
    });
  }
}
