// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/features/stories/library/library.dart'
    show StoryMarks;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/one_tap/one_tap.dart'
    show OneTapScreen;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'support/library_story.dart';
import 'support/made_together.dart';
import 'support/quiet_hints.dart';
import 'support/typing.dart';
import 'support/tapping.dart';

/// "One idea, one tap" on a device (plan story-types-b-c) with a fake writer behind the real
/// one (nothing leaves the device): home → "Create a story" → "One idea, one tap" → the idea
/// "The owl gives a party" → the review shows the story, made from the library (the owl from a
/// drawing without a stage set, offered as optional); it plays. Without figures the way is
/// offered but can't be chosen. Screenshot `one-tap-idea-en`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('an idea becomes a story from the library and plays',
      (tester) async {
    final w = LibraryStoryWorld();
    await w.seed(tester);
    await binding.convertFlutterSurfaceToImage();
    await w.startApp(tester);
    await w.tapKey(tester, 'homeCreateStory');
    expect(find.byKey(const ValueKey('createFromIdea-disabled')), findsNothing);
    await w.tapKey(tester, 'createFromIdea');
    await w.waitFor(tester, find.byType(OneTapScreen));
    expect(find.byKey(const ValueKey('oneTapWithLibrary')), findsNothing);
    await typeInto(tester, find.byKey(const ValueKey('oneTapPrompt')),
        'The owl gives a party');
    await binding.takeScreenshot('one-tap-idea-en');
    await w.tapKey(tester, 'oneTapGo');
    // A run from an idea has no picture: it ends on "Made together" of its story, whose
    // row opens the review.
    await reviewFromChain(tester);
    await w.settle(tester);

    final request = w.gateway.texts.single;
    expect(request, contains('Optional figures from the family\'s library'));
    expect(request, contains('"Owl"'));
    final summary = (await w.stories.stories()).single;
    expect(summary.isDraft, isTrue);
    final story = (await w.stories.story(summary.id))!;
    expect(story.marks,
        containsAll([StoryMarks.madeFromIdea, StoryMarks.withLibraryThings]));
    expect(story.brief!.prompt, 'The owl gives a party');
    // The owl was cast: its drawing is a source of the story.
    expect(story.sources, contains(DrawingRef(w.sheet.id.value)));

    await w.tapKey(tester, 'reviewPlay', settled: false);
    await w.waitFor(tester, find.byType(TheaterScreen));
    await w.waitFor(tester, find.byKey(const ValueKey('close')));
    await tapWhenFree(tester, find.byKey(const ValueKey('close')),
        settles: false);
    await w.settle(tester);
    expect(find.byType(TheaterScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without figures the idea way waits for a scan', (tester) async {
    final w = LibraryStoryWorld();
    await w.seed(tester, figures: false);
    await w.startApp(tester);
    await w.tapKey(tester, 'homeCreateStory');
    expect(
        find.byKey(const ValueKey('createFromIdea-disabled')), findsOneWidget);
    await tapWhenFree(tester, find.byKey(const ValueKey('createFromIdea')));
    await w.settle(tester);
    expect(find.byType(OneTapScreen), findsNothing);
    expect(w.gateway.texts, isEmpty);
  });
}
