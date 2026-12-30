// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import 'support/item_pages.dart';
import 'support/library_story.dart';
import 'support/quiet_hints.dart';

/// The things' pages and their links on a real device (plan item-pages-and-links; ADR-0033,
/// ADR-0034), phone and tablet. The library holds the picture "room" with the fox, the stage
/// set "Meadow" made from it and the story "Fox story" on that stage set.
///
/// Pictures → the room's page → the fox → "From this picture" back to the room's page (opened
/// once, returned to) → the stage set made from it → its story → back down the stack.
/// Then "Not a figure" on the fox in the stage set editor: the question names the stage set,
/// asks no parent gate, and afterwards the fox is gone from the Figures tab and the picture
/// shows it again on the plate that had painted it out. Screenshots `item-page-picture`,
/// `item-page-stage-set`, `item-page-story`, `item-pages-not-a-figure`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
      'a picture, its figure, its stage set and its story open one another; '
      '"Not a figure" puts the fox back into its picture', (tester) async {
    final w = LibraryStoryWorld();
    await w.seed(tester);
    await tester.runAsync(() => w.stories.save(Story(
          id: const StoryId('fox'),
          title: 'Fox story',
          language: 'en',
          createdAt: DateTime.utc(2026, 12, 12),
          updatedAt: DateTime.utc(2026, 12, 12),
          sources: [DrawingRef(w.room.id.value)],
          content: ScriptedStory(StoryScript(cast: [
            CastMember(
                id: const RoleId('fox'),
                name: 'Fox',
                figure: FigureRef(w.fox.id.value)),
          ], scenes: [
            Scene(
                id: 'one',
                backdrop: const ScreenBackdrop(ScreenRef('meadow/sc1')),
                timeline: const [SayStep(Narrator(), 'Once.')]),
          ])),
        )));
    await binding.convertFlutterSurfaceToImage();
    await w.startApp(tester);

    Finder key(String key) => find.byKey(ValueKey(key));

    /// Taps the widget with [key] on the screen on top (a page scrolls as a whole).
    Future<void> tap(String name) async {
      await w.waitFor(tester, key(name));
      await bringIntoReach(tester, key(name).first);
      await tester.pumpAndSettle();
      await tester.tap(key(name).first);
      await w.settle(tester);
    }

    final room = w.room.id.value;
    final fox = w.fox.id.value;

    // Pictures → the room's page: its figure and what was made from it.
    await tap('library');
    await tap('libraryTab-images');
    await tap('openDrawing-$room');
    await w.waitFor(tester, key('picturePage'));
    await w.waitFor(tester, key('pictureFigure-$fox'));
    expect(key('pictureUse-stageSet-meadow'), findsOneWidget);
    expect(key('pictureUse-story-fox'), findsOneWidget);
    await binding.takeScreenshot('item-page-picture');

    // → the fox → "From this picture": back on the room's page, opened once.
    await tap('pictureFigure-$fox');
    await w.waitFor(tester, key('figureSheet'));
    await tap('figureFromPicture');
    expect(key('figureSheet'), findsNothing);
    expect(key('picturePage'), findsOneWidget);

    // → the stage set made from it → its story.
    await tap('pictureUse-stageSet-meadow');
    await w.waitFor(tester, key('stageSetPage'));
    expect(key('stageSetPicture-$room'), findsOneWidget);
    await binding.takeScreenshot('item-page-stage-set');
    await tap('stageSetStory-fox');
    await w.waitFor(tester, key('storyPage'));
    expect(key('storyStageSets-meadow'), findsOneWidget);
    await binding.takeScreenshot('item-page-story');

    // Back down the stack: the stage set, the picture, the tab.
    await leavePage(tester);
    expect(key('storyPage'), findsNothing);
    expect(key('stageSetPage'), findsOneWidget);
    await leavePage(tester);
    expect(key('picturePage'), findsOneWidget);
    await leavePage(tester);
    expect(key('libraryImages'), findsOneWidget);

    // A plate made on request that paints the fox out, as "stage set from an image" makes.
    // The room has a second cut-out, the hare: with the fox alone, "all but the fox" would
    // be the automatic plate.
    final hare = (await tester.runAsync(
            () => w.library.addFigures(w.room.id, [w.draftOf('Hare')])))!
        .single;
    await w.settle(tester);
    final container =
        ProviderScope.containerOf(tester.element(key('libraryImages')));
    final plate = (await tester.runAsync(() => container
        .read(backgroundPlatesProvider)
        .makePlate(w.room.id, {w.fox.id})))!;
    expect(plate.plate, ChosenRemoved({w.fox.id}));

    // "Not a figure" on the fox in the stage set editor: one question that names where it
    // is used, no parent gate.
    await tap('libraryTab-stageSets');
    await tap('stageSet-meadow');
    await tap('stageSetEdit');
    await tap('stageSetFigure-0');
    await tap('stageSetNotAFigure');
    expect(key('parentGate'), findsNothing);
    expect(tester.widget<Text>(key('notAFigureUsedIn')).data,
        allOf(contains('Meadow'), contains('Fox story')));
    await binding.takeScreenshot('item-pages-not-a-figure');
    await tap('notAFigureYes');
    final gone = Stopwatch()..start();
    while (await tester.runAsync(() => w.library.figure(w.fox.id)) != null) {
      expect(gone.elapsed, lessThan(const Duration(seconds: 30)),
          reason: 'the fox is put back');
      await w.settle(tester);
    }
    expect(key('stageSetFigure-0'), findsNothing,
        reason: 'it left the stage set being edited');

    // The picture shows the fox again: the plate that had painted it out is painted again
    // under its id and names it no longer (ADR-0034). In the background: waited for.
    final painted = Stopwatch()..start();
    while (true) {
      final now =
          (await tester.runAsync(() => w.library.figure(plate.id)))?.plate;
      if (now is ChosenRemoved && now.removed.isEmpty) break;
      expect(painted.elapsed, lessThan(const Duration(minutes: 2)),
          reason: 'the plate is painted again');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    }

    // Leave the editor (its change is the removed figure: discard), then the library: the
    // fox is gone from the Figures tab, and the room's page shows the hare only.
    await tester.binding.handlePopRoute();
    await w.settle(tester);
    if (key('stageSetLeaveDiscard').evaluate().isNotEmpty) {
      await tap('stageSetLeaveDiscard');
    }
    await backToLibrary(tester);
    await tap('libraryTab-figures');
    expect(key('figure-$fox'), findsNothing);
    await tap('libraryTab-images');
    await tap('openDrawing-$room');
    await w.waitFor(tester, key('pictureFigure-${hare.id.value}'));
    expect(key('pictureFigure-$fox'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
