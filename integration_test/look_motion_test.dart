// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/demo/demo_art.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/app/library_home_screen.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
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

import '../test/fixtures/drawings/synthetic.dart';
import 'support/quiet_hints.dart';
import 'support/start_app.dart';

/// The look's motion on a real device (plan motion-and-sound, Acceptance): home → library → a
/// figure → back → back with the kids' preset, once with animations on (whatever the device's
/// setting: the test sets the flag itself, so it also runs with them on a CI emulator whose
/// animations are off) and once with reduced motion. With animations the library is laid on
/// as a sheet and torn off again (Zeichenblock); with reduced motion each change is a cut.
/// The look's sounds are wired as in the app and play on the device's quiet player.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  /// The wrapping a running change puts around the library's screen.
  Finder changing() => find.ancestor(
      of: find.byType(LibraryHomeScreen),
      matching: find.byType(FractionalTranslation));

  bool shows(Finder finder) => finder.evaluate().isNotEmpty;

  /// The animation of the library's screen change.
  Animation<double> changeOf(WidgetTester tester) => ModalRoute.of(
          tester.element(find.byType(LibraryHomeScreen, skipOffstage: false)))!
      .animation!;

  /// Pumps frames until [done] holds (bounded by real time). Not `pumpAndSettle`: with the
  /// device's animations on, a screen may never be still (a progress ring, a blinking cursor).
  Future<void> until(
      WidgetTester tester, String what, bool Function() done) async {
    final clock = Stopwatch()..start();
    while (!done()) {
      if (clock.elapsed > const Duration(seconds: 30)) {
        fail('Waited 30 s for $what.');
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// A moment for what just changed to finish (longer than any screen change).
  Future<void> calm(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final animations in [true, false]) {
    testWidgets(
        'home, library, a figure and back, '
        '${animations ? 'with animations' : 'with reduced motion'}',
        (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: !animations);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final root = await Directory.systemTemp.createTemp('look_motion');
      addTearDown(() => root.delete(recursive: true));
      final library = DriftDrawingLibrary(
          DrawingsDatabase(NativeDatabase.memory()),
          DrawingFiles(() async => root));
      addTearDown(library.close);
      final stageSets = DriftStageSetLibrary(
          StoriesDatabase(NativeDatabase.memory()),
          () async => Directory('${root.path}/stories'));
      addTearDown(stageSets.close);
      final stories =
          DriftStoryLibrary(StoriesDatabase(NativeDatabase.memory()));
      addTearDown(stories.close);
      // one drawing (a synthetic sheet) with a demo figure
      final fox = (await tester.runAsync(() async {
        final sheets = await separateSheets(width: 1000, height: 714);
        final png = await renderPng(paintFox, const ui.Size(200, 200));
        final drawing = await library.addDrawing(sheets[0].jpeg);
        final [fox] = await library.saveFigures(drawing.id, [
          FigureDraft(
            spritePng: png,
            maskPng: png,
            box: PixelBox(x: 50, y: 100, width: 200, height: 200),
            defaultRole: DefaultRole.actor,
            name: 'Fox',
          ),
        ]);
        return fox;
      }))!;

      await pumpKritzelApp(tester, key: ValueKey(animations), overrides: [
        drawingLibraryProvider.overrideWithValue(library),
        stageSetLibraryProvider.overrideWithValue(stageSets),
        storyLibraryProvider.overrideWithValue(stories),
        // the kids' preset, whatever this device chose before
        initialLookChoiceProvider.overrideWithValue(LookChoice.defaults),
      ]);
      final home = find.byKey(const ValueKey('library'));
      await until(tester, 'the home', () => shows(home.hitTestable()));
      await calm(tester);
      expect(
          KritzelThemeScope.of(tester.element(home)).preset.id, PresetId.kids);
      expect(MediaQuery.disableAnimationsOf(tester.element(home)), !animations);

      // home → library: the theme's change, then the screen alone
      // The change is stretched a hundred times while the test looks at it (38 s instead of
      // 380 ms), so even an emulator that stalls for seconds between two frames shows it
      // under way; then it runs at its own speed again.
      timeDilation = 100;
      await tester.tap(home);
      await until(
          tester, 'the library', () => shows(find.byType(LibraryHomeScreen)));
      await tester.pump();
      expect(changeOf(tester).status, AnimationStatus.forward);
      expect(changing(), animations ? findsOneWidget : findsNothing);
      // with reduced motion the screen is simply there, in its place
      if (!animations) {
        expect(tester.getTopLeft(find.byType(LibraryHomeScreen)), Offset.zero);
      }
      expect(
          Theme.of(tester.element(find.byType(LibraryHomeScreen)))
              .pageTransitionsTheme
              .builders[TargetPlatform.android],
          const LookPageTransitionsBuilder(ScreenChanges.tearOrLay));
      timeDilation = 1;
      await until(tester, 'the library alone', () => !shows(changing()));
      expect(tester.getTopLeft(find.byType(LibraryHomeScreen)), Offset.zero);

      // library → a figure (its sheet) → back: the library is still there, in reach
      // (the library opens on Stories, plan library-filter-sort)
      await tester.tap(find.byKey(const ValueKey('libraryTab-figures')));
      final figure = find.byKey(ValueKey('figure-${fox.id.value}'));
      await until(tester, 'the figure', () => shows(figure.hitTestable()));
      await tester.tap(figure);
      final sheet = find.byKey(const ValueKey('figureSheet'));
      await until(tester, 'the figure\'s sheet', () => shows(sheet));
      await calm(tester);
      await tester.binding.handlePopRoute();
      await until(tester, 'the sheet closed', () => !shows(sheet));
      expect(find.byType(LibraryHomeScreen), findsOneWidget);

      // a tab still answers
      await tester.tap(find.byKey(const ValueKey('libraryTab-images')));
      await until(
          tester, 'the Images tab', () => shows(find.byType(ImagesTab)));
      await calm(tester);

      // back → home: torn off, then gone
      // Stretched again: with animations the sheet is seen on its way off; with reduced
      // motion the screen is gone long before the stretched change could have ended.
      final leaving = changeOf(tester);
      timeDilation = 100;
      await tester.binding.handlePopRoute();
      await until(
          tester,
          animations ? 'the sheet on its way' : 'the cut',
          () => animations
              ? shows(changing())
              : !shows(find.byType(LibraryHomeScreen)));
      expect(leaving.status, AnimationStatus.reverse);
      expect(find.byType(LibraryHomeScreen),
          animations ? findsOneWidget : findsNothing);
      timeDilation = 1;
      await until(tester, 'the library gone',
          () => !shows(find.byType(LibraryHomeScreen)));
      expect(home, findsOneWidget);
      // home is in reach again: the library opens once more
      await calm(tester);
      await tester.tap(home);
      await until(tester, 'the library again',
          () => shows(find.byType(LibraryHomeScreen)) && !shows(changing()));
    });
  }
}
