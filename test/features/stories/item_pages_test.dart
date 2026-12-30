// SPDX-License-Identifier: AGPL-3.0-or-later

// The Stage set page and the Story page (plan item-pages-and-links, T3): the zones, the rows
// of links through the door, the actions; at phone and tablet sizes, in English and German,
// at text scale 1.0 and 2.0.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_usage.dart';
import '../../support/finding.dart';
import '../../support/real_io.dart';
import '../drawings/library_tabs/library_tab_harness.dart';

/// Records what it was asked to play.
final class _Stage implements StoryStage {
  final played = <String>[];

  @override
  Future<void> playStory(BuildContext context, StoryId story) async =>
      played.add('story ${story.value}');

  @override
  Future<void> playDraft(BuildContext context, Story story) async =>
      played.add('draft ${story.id.value}');

  @override
  Future<void> playStageSet(BuildContext context, StageSet set,
          {required bool Function(FigureRef figure) available,
          List<ShowFigure> extras = const [],
          bool stored = true}) async =>
      played.add('stage set ${set.id.value}');

  @override
  Future<void> tryOnStage(BuildContext context, {StageSetId? stageSet}) async {}
}

/// Records the stories it was asked to edit.
final class _Editing implements StoryEditing {
  final edited = <String>[];

  @override
  Future<void> edit(BuildContext context, StoryId story,
          {LinePath? at}) async =>
      edited.add(story.value);
}

void main() {
  final h = LibraryTabHarness.install();

  /// A door that records what it was asked to open.
  (ItemLinks, List<ResourceRef>) recordingLinks() {
    final opened = <ResourceRef>[];
    return (
      ItemLinks(
          open: (_, item) async => opened.add(item),
          preview: (item, {size = 72}) => const SizedBox.shrink()),
      opened
    );
  }

  /// The stage set "garden": the room's Tree as its plate, Mia on it.
  Future<void> saveGarden(WidgetTester tester) async {
    await tester.runAsync(() => h.stageSets.save(StageSet(
          id: const StageSetId('garden'),
          title: 'Garden',
          screens: [
            StageScreen(
                id: const ScreenId('one'),
                base: const PaperScreenBase(),
                figures: [
                  PlacedFigure(
                      figure: FigureRef(h.figures['Mia']!.id.value),
                      x: 0.5,
                      y: 0.8,
                      role: StageRole.actor,
                      makesSounds: true),
                ]),
          ],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        )));
  }

  /// The story "trip": on the garden, Mia plays, made from the room.
  Future<void> saveTrip(WidgetTester tester) async {
    await tester.runAsync(() => h.stories.save(Story(
          id: const StoryId('trip'),
          title: 'Dragon trip',
          language: 'en',
          createdAt: DateTime.utc(2026, 12, 1),
          updatedAt: DateTime.utc(2026, 12, 1),
          sources: [DrawingRef(h.room.id.value)],
          content: ScriptedStory(StoryScript(cast: [
            CastMember(
                id: const RoleId('mia'),
                name: 'Mia',
                figure: FigureRef(h.figures['Mia']!.id.value)),
          ], scenes: [
            Scene(
                id: 'one',
                backdrop: const ScreenBackdrop(ScreenRef('garden/one')),
                timeline: const [SayStep(Narrator(), 'Once.')]),
          ])),
        )));
  }

  double top(WidgetTester tester, String key) =>
      tester.getTopLeft(find.byKey(ValueKey(key), skipOffstage: false)).dy;

  for (final (size, label) in librarySizes) {
    for (final locale in ['en', 'de']) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
            'the stage set\'s page: made from, figures, stories, tags, actions '
            '($label, $locale, ×$scale)', (tester) async {
          await h.fill(tester);
          await saveGarden(tester);
          final l10n = lookupAppLocalizations(Locale(locale));
          final (links, opened) = recordingLinks();
          final stage = _Stage();
          StageSetId? made;
          final usage = FakeUsage({
            const ResourceRef(ResourceKind.stageSet, 'garden'): [
              const ResourceUse(
                  ResourceRef(ResourceKind.story, 'trip'), 'Dragon trip'),
            ],
          });
          await h.pump(
              tester,
              size,
              StageSetsTab(
                  onTry: (_, __) {}, onMakeStory: (_, id) => made = id),
              locale: locale,
              textScale: scale,
              stageSetUsage: usage,
              extra: [
                storiesItemLinksProvider.overrideWithValue(links),
                ...storyStageOverrides(stage),
              ]);
          await h.tapKey(tester, 'stageSet-garden');
          expect(find.byKey(const ValueKey('stageSetPage')), findsOneWidget);
          expect(
              tester
                  .widget<Text>(find.byKey(const ValueKey('stageSetName')))
                  .data,
              'Garden');

          // Made from Mia's picture; Mia stands on it; the story plays on it. Then the tags.
          final mia = h.figures['Mia']!.id.value;
          expect(
              top(tester, 'stageSetMadeFrom') < top(tester, 'stageSetFigures'),
              isTrue);
          expect(
              top(tester, 'stageSetFigures') < top(tester, 'stageSetStories'),
              isTrue);
          expect(top(tester, 'stageSetStories') < top(tester, 'stageSetTags'),
              isTrue);
          await h.tapKey(tester, 'stageSetPicture-${h.room.id.value}');
          await h.tapKey(tester, 'stageSetFigure-$mia');
          await h.tapKey(tester, 'stageSetStory-trip');
          expect(opened, [
            ResourceRef(ResourceKind.drawing, h.room.id.value),
            ResourceRef(ResourceKind.figure, mia),
            const ResourceRef(ResourceKind.story, 'trip'),
          ]);

          // "Make a story" first; one "Play", "Try with other figures" beside it.
          expect(actionLabel(tester, 'stageSetMakeStory'), l10n.makeStory);
          expect(actionLabel(tester, 'stageSetPlayThrough'), l10n.stageSetPlay);
          expect(actionLabel(tester, 'stageSetTry'), l10n.stageSetTryOthers);
          await h.tapKey(tester, 'stageSetPlayThrough');
          expect(stage.played, ['stage set garden']);
          await h.tapKey(tester, 'stageSetMakeStory');
          expect(made, const StageSetId('garden'));
          expect(find.byKey(const ValueKey('stageSetPage')), findsOneWidget,
              reason: 'not on a trip: the page stays');
          expect(tester.takeException(), isNull);
        });

        testWidgets(
            'the story\'s page: made from its stage set, figures and picture; '
            'play and edit ($label, $locale, ×$scale)', (tester) async {
          await h.fill(tester);
          await saveGarden(tester);
          await saveTrip(tester);
          final l10n = lookupAppLocalizations(Locale(locale));
          final (links, opened) = recordingLinks();
          final stage = _Stage();
          final editing = _Editing();
          final madeFrom = <String>[];
          await h.pump(
              tester,
              size,
              StoriesTab(
                  onMakeNewFrom: (_, id) async => madeFrom.add(id.value)),
              locale: locale,
              textScale: scale,
              extra: [
                storiesItemLinksProvider.overrideWithValue(links),
                ...storyStageOverrides(stage),
                ...storyEditingOverrides(editing),
              ]);
          // The round button plays; the card opens the page.
          await h.tapKey(tester, 'playStoryButton-trip');
          expect(stage.played, ['story trip']);
          await h.tapKey(tester, 'playStory-trip');
          expect(find.byKey(const ValueKey('storyPage')), findsOneWidget);
          expect(
              tester.widget<Text>(find.byKey(const ValueKey('storyName'))).data,
              'Dragon trip');
          await pumpUntilRealIo(
              tester,
              () => find
                  .byKey(const ValueKey('storyMadeFrom'), skipOffstage: false)
                  .evaluate()
                  .isNotEmpty,
              what: 'what it was made from');
          expect(find.text(l10n.itemMadeFrom, skipOffstage: false),
              findsOneWidget);

          final mia = h.figures['Mia']!.id.value;
          await h.tapKey(tester, 'storyStageSets-garden');
          await h.tapKey(tester, 'storyFigures-$mia');
          await h.tapKey(tester, 'storyPictures-${h.room.id.value}');
          expect(opened, [
            const ResourceRef(ResourceKind.stageSet, 'garden'),
            ResourceRef(ResourceKind.figure, mia),
            ResourceRef(ResourceKind.drawing, h.room.id.value),
          ]);

          expect(actionLabel(tester, 'storyPagePlay'), l10n.playStory);
          await h.tapKey(tester, 'storyPagePlay');
          expect(stage.played, ['story trip', 'story trip']);
          await h.tapKey(tester, 'storyPageEdit');
          expect(editing.edited, ['trip']);
          await h.tapKey(tester, 'storyPageMakeNewFrom');
          expect(madeFrom, ['trip']);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('the story\'s page deletes behind the parent gate and closes',
      (tester) async {
    await h.fill(tester);
    await saveTrip(tester);
    await h.pump(tester, const Size(390, 844), const StoriesTab());
    await h.tapKey(tester, 'playStory-trip');
    // On a trip (no doors) there is no "Make a new story from this" and no "Translate".
    await h.openMore(tester);
    expect(find.byKey(const ValueKey('storyPageMakeNewFrom')), findsNothing);
    expect(find.byKey(const ValueKey('storyPageTranslate')), findsNothing);
    await h.tapKey(tester, 'storyPageDelete');
    expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
    await h.answerGate(tester);
    await pumpUntilRealIo(tester,
        () => find.byKey(const ValueKey('storyPage')).evaluate().isEmpty,
        what: 'the page to close');
    expect(await tester.runAsync(() => h.stories.stories()), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a draft\'s page is its review', (tester) async {
    await h.fill(tester);
    await saveTrip(tester);
    await tester.runAsync(() async {
      final story = (await h.stories.story(const StoryId('trip')))!;
      await h.stories.save(story.copyWith(marks: {SystemMark.draft}));
    });
    final opened = <String>[];
    await h.pump(tester, const Size(390, 844),
        StoriesTab(onOpenDraft: (_, id) async => opened.add(id.value)));
    await h.tapKey(tester, 'playStory-trip');
    expect(opened, ['trip']);
    expect(find.byKey(const ValueKey('storyPage')), findsNothing);
  });

  testWidgets('on a trip the stage set\'s page adds to the story and goes back',
      (tester) async {
    await h.fill(tester);
    await saveGarden(tester);
    StageSetId? added;
    await h.pump(tester, const Size(1024, 1366),
        StageSetsTab(onMakeStory: (_, id) => added = id, addToStory: true));
    await h.tapKey(tester, 'stageSet-garden');
    expect(actionLabel(tester, 'stageSetMakeStory'), 'Add to my story');
    await h.tapKey(tester, 'stageSetMakeStory');
    expect(added, const StageSetId('garden'));
    expect(find.byKey(const ValueKey('stageSetPage')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
