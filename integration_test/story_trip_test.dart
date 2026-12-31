// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/library_home_screen.dart';
import 'package:kritzel_theater/features/stories/library/library.dart'
    show StoryMarks;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import 'support/library_story.dart';
import 'support/quiet_hints.dart';
import 'support/typing.dart';
import 'support/look_finders.dart';

/// The trip from the builder into the library and back (plan story-types-b-c) on a device,
/// with a fake writer behind the real one (nothing leaves the device): home → "Create a story"
/// → "Build from your library" → the wish → "Get more from the library" → the library in its
/// trip form → the owl picked and added ("Add to my story"), the stage set "Meadow" added from
/// its sheet → "Back to my story" → the builder shows both with the wish kept → write → the
/// review; the story's brief holds both. Screenshot `story-trip-en`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('a trip into the library brings figures and a stage set back',
      (tester) async {
    final w = LibraryStoryWorld();
    await w.seed(tester);
    await binding.convertFlutterSurfaceToImage();
    await w.startApp(tester);
    await w.tapKey(tester, 'homeCreateStory');
    await w.tapKey(tester, 'createFromLibrary');
    expect(find.byKey(const ValueKey('storyMaker')), findsOneWidget);
    await typeInto(tester, find.byKey(const ValueKey('makerPrompt')),
        'The owl gives a party');
    await w.tapKey(tester, 'makerVisitLibrary');

    // The library's trip form.
    expect(find.byType(LibraryHomeScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('tripBar')), findsOneWidget);
    await binding.takeScreenshot('story-trip-en');
    await w.tapKey(tester, 'figuresPickForStory');
    await w.tapKey(tester, 'figure-${w.owl.id.value}');
    await w.tapKey(tester, 'figuresMakeStory');
    expect(find.byKey(const ValueKey('tripBar')), findsOneWidget);
    await w.tapKey(tester, 'libraryTab-stageSets');
    await w.tapKey(tester, 'stageSet-meadow');
    await w.tapKey(tester, 'stageSetMakeStory');
    await w.tapKey(tester, 'tripBack');

    // Back in the builder: what was added, the wish kept.
    expect(find.byType(LibraryHomeScreen), findsNothing);
    expect(
        find.byKey(ValueKey('makerFigure-${w.owl.id.value}')), findsOneWidget);
    expect(find.byKey(const ValueKey('makerStageSet-meadow')), findsOneWidget);
    expect(shown('The owl gives a party'), findsOneWidget);
    await w.tapKey(tester, 'makerWrite');
    await w.waitFor(tester, find.byKey(const ValueKey('storyReview')));
    await w.settle(tester);

    final summary = (await w.stories.stories()).single;
    final story = (await w.stories.story(summary.id))!;
    expect(story.marks, contains(StoryMarks.madeFromPicks));
    expect(story.brief!.stageSets, const [StageSetId('meadow')]);
    expect(story.brief!.figures, contains(FigureRef(w.owl.id.value)));
    // The stage set's picture is a source, as for every story built from a stage set.
    expect(story.sources, contains(DrawingRef(w.room.id.value)));
    expect(tester.takeException(), isNull);
  });
}
