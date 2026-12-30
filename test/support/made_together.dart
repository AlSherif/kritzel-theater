// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/maker/maker.dart'
    show storyReviewRoute;
import 'package:kritzel_theater/features/stories/stories.dart'
    show
        ItemLinks,
        MadeTogetherScreen,
        StoryId,
        storiesItemLinksProvider,
        storyLibraryProvider;
import 'package:material_ui/material_ui.dart';

/// Opens the story [item] in its review, as the app opens a draft's page.
Future<void> openStoryReviewOf(BuildContext context, ResourceRef item) async {
  final story = await ProviderScope.containerOf(context, listen: false)
      .read(storyLibraryProvider)
      .story(StoryId(item.id));
  if (story != null && context.mounted) {
    await Navigator.of(context).push(storyReviewRoute(context, story));
  }
}

/// The things' pages for tests of a one-tap run (plan made-together): a story opens in its
/// review; nothing else opens, and nothing is pictured.
List<Override> storyOpensInReview() => [
      storiesItemLinksProvider.overrideWithValue(ItemLinks(
          open: (context, item) async {
            if (item.kind == ResourceKind.story) {
              await openStoryReviewOf(context, item);
            }
          },
          preview: (item, {size = 72}) => const SizedBox.shrink())),
    ];

/// A one-tap run ended on "Made together" (plan made-together): checks the page is there and
/// opens the story from its row, one tap. Needs [storyOpensInReview]; [settle] lets the
/// test's real I/O finish.
Future<void> openStoryFromChain(
    WidgetTester tester, Future<void> Function(WidgetTester) settle) async {
  expect(find.byType(MadeTogetherScreen), findsOneWidget);
  final row = find.descendant(
      of: find.byKey(const ValueKey('chainRow-story')),
      matching: find.byKey(const ValueKey('stepRowOpen')));
  expect(row, findsOneWidget);
  await tester.ensureVisible(row);
  await settle(tester);
  await tester.tap(row);
  await settle(tester);
}
