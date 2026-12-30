// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/fake_usage.dart';
import '../../../support/finding.dart';
import '../../../support/real_io.dart';
import '../../drawings/library_tabs/library_tab_harness.dart';

void main() {
  final h = LibraryTabHarness.install();

  Future<StageSet> saveSet(WidgetTester tester, String id,
          {String? title,
          List<String> tags = const [],
          ScreenBase base = const PaperScreenBase(),
          DateTime? created}) async =>
      (await tester.runAsync(() => h.stageSets.save(StageSet(
            id: StageSetId(id),
            title: title,
            tags: tags,
            screens: [
              StageScreen(base: base, figures: [
                PlacedFigure(
                    figure: FigureRef(h.figures['Mia']!.id.value),
                    x: 0.5,
                    y: 0.8,
                    role: StageRole.actor,
                    makesSounds: true),
              ]),
            ],
            createdAt: created ?? DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ))))!;

  for (final (size, label) in librarySizes) {
    testWidgets('lists stage sets; the page offers its actions ($label)',
        (tester) async {
      await h.fill(tester);
      await saveSet(tester, 'a', title: 'Garden');
      StageSetId? tried;
      await h.pump(tester, size, StageSetsTab(onTry: (_, id) => tried = id));
      expect(find.byKey(const ValueKey('newStageSet')), findsOneWidget);
      expect(find.text('Garden'), findsOneWidget);
      await h.tapKey(tester, 'stageSet-a');
      expect(find.byKey(const ValueKey('stageSetPage')), findsOneWidget);
      // One "Play" with "Try with other figures" beside it (round 5, R5-13), then "Edit".
      for (final key in [
        'stageSetPlayThrough',
        'stageSetTry',
        'stageSetEdit',
        'stageSetTags',
      ]) {
        expect(find.byKey(ValueKey(key), skipOffstage: false), findsOneWidget,
            reason: key);
      }
      expect(actionLabel(tester, 'stageSetTry'), 'Try with other figures');
      // The tags stand below the links, above the actions.
      double top(String key) =>
          tester.getTopLeft(find.byKey(ValueKey(key), skipOffstage: false)).dy;
      expect(top('stageSetFigures') < top('stageSetTags'), isTrue);
      await h.openMore(tester);
      for (final key in [
        'stageSetDescribe',
        'stageSetDuplicate',
        'stageSetRename',
        'stageSetDelete',
      ]) {
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
      }
      await h.closeMore(tester);
      await h.tapKey(tester, 'stageSetTry');
      expect(tried, const StageSetId('a'));
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in [librarySizes.first, librarySizes.last]) {
    testWidgets('"Make a story" shows with its callback ($label)',
        (tester) async {
      await h.fill(tester);
      await saveSet(tester, 'a', title: 'Garden');
      StageSetId? made;
      await h.pump(
          tester, size, StageSetsTab(onMakeStory: (_, id) => made = id));
      await h.tapKey(tester, 'stageSet-a');
      await h.tapKey(tester, 'stageSetMakeStory');
      expect(made, const StageSetId('a'));
      await h.closeSheet(tester);
      // Without its callback there is none: "Play" comes first.
      await h.pump(tester, size, const StageSetsTab());
      await h.tapKey(tester, 'stageSet-a');
      expect(find.byKey(const ValueKey('stageSetMakeStory')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'en' : 'de';
    testWidgets(
        '"Story in one tap" on a stage set\'s page, and the tab as the picker '
        'of "From a stage set" ($label, $locale)', (tester) async {
      await h.fill(tester);
      await saveSet(tester, 'a', title: 'Garden');
      await saveSet(tester, 'b', title: 'Forest');
      final asked = <StageSetId>[];
      void door(BuildContext context, StageSetId id) => asked.add(id);
      await h.pump(tester, size, const StageSetsTab(),
          locale: locale,
          extra: [stageSetOneTapProvider.overrideWithValue(door)]);
      await h.tapKey(tester, 'stageSet-a');
      // The page's action (under "more" where the page is narrow).
      await h.tapKey(tester, 'stageSetStoryInOneTap');
      await h.settle(tester);
      expect(asked, const [StageSetId('a')]);

      // The picker: pick mode only, one stage set, nothing to delete or tag.
      asked.clear();
      await h.closeSheet(tester);
      await h.pump(tester, size,
          StageSetsTab(key: const ValueKey('picker'), pickForStory: door),
          locale: locale,
          extra: [stageSetOneTapProvider.overrideWithValue(door)]);
      expect(find.byKey(const ValueKey('stageSetsPickBar')), findsOneWidget);
      expect(find.byKey(const ValueKey('stageSetsPickDelete')), findsNothing);
      expect(find.byKey(const ValueKey('stageSetsPickTag')), findsNothing);
      expect(find.byKey(const ValueKey('newStageSet')), findsNothing);
      await h.tapKey(tester, 'stageSet-a');
      expect(find.byKey(const ValueKey('stageSetPage')), findsNothing);
      // One at a time: the second pick takes the first one's place.
      await h.tapKey(tester, 'stageSet-b');
      await h.tapKey(tester, 'stageSetsStoryInOneTap');
      expect(asked, const [StageSetId('b')]);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('empty: invites a new stage set (German)', (tester) async {
    await h.pump(tester, const Size(390, 844), const StageSetsTab(),
        locale: 'de');
    expect(actionLabel(tester, 'newStageSet'), 'Neue Kulisse');
    expect(find.byKey(const ValueKey('libraryNoStageSets')), findsOneWidget);
  });

  testWidgets('views by drawing and by tag', (tester) async {
    await h.fill(tester);
    // Any figure can be a screen's base; its drawing groups the stage set.
    final plate = h.figures['Tree']!;
    await saveSet(tester, 'onRoom',
        title: 'Room',
        tags: ['home'],
        base: PlateScreenBase(FigureRef(plate.id.value)));
    await saveSet(tester, 'onPaper', title: 'Paper set');
    await h.pump(tester, const Size(1024, 1366), const StageSetsTab());
    await groupBy(tester, 'picture', settle: h.settle);
    expect(find.byKey(ValueKey('stageSetSection-${h.room.id.value}')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('stageSetSection-paper')), findsOneWidget);
    await groupBy(tester, 'tag', settle: h.settle);
    expect(
        find.byKey(const ValueKey('stageSetSection-tag-home')), findsOneWidget);
    expect(find.byKey(const ValueKey('stageSetSection-noTag')), findsOneWidget);
    await groupBy(tester, null, settle: h.settle);
  });

  testWidgets('rename and tags change the stage set; delete needs the gate',
      (tester) async {
    await h.fill(tester);
    await saveSet(tester, 'a', title: 'Garden');
    await h.pump(tester, const Size(390, 844), const StageSetsTab());
    await h.tapKey(tester, 'stageSet-a');
    await h.tapKey(tester, 'stageSetRename');
    await tester.enterText(
        find.byKey(const ValueKey('layoutNameField')), 'Park');
    await h.tapKey(tester, 'layoutNameOk');
    await pumpUntilRealIo(
        tester,
        () =>
            tester
                .widget<Text>(find.byKey(const ValueKey('stageSetName')))
                .data ==
            'Park',
        what: 'the new name on the page');

    await tester.enterText(
        find.descendant(
            of: find.byKey(const ValueKey('stageSetTags')),
            matching: find.byType(TextField)),
        'trees\n');
    await h.settle(tester);
    await h.closeSheet(tester);
    expect(
        (await tester
                .runAsync(() => h.stageSets.stageSet(const StageSetId('a'))))!
            .tags,
        ['trees']);

    await h.tapKey(tester, 'stageSet-a');
    await h.tapKey(tester, 'stageSetDelete');
    expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
    await h.answerGate(tester);
    // Gone: its page closes.
    await pumpUntilRealIo(tester,
        () => find.byKey(const ValueKey('stageSetPage')).evaluate().isEmpty,
        what: 'the page to close');
    expect(find.text('Park'), findsNothing);
    expect(await tester.runAsync(() => h.stageSets.stageSets()), isEmpty);
  });

  testWidgets('tags added in the sheet survive "Edit" from the same sheet',
      (tester) async {
    await h.fill(tester);
    await saveSet(tester, 'a', title: 'Garden');
    await h.pump(tester, const Size(390, 844), const StageSetsTab());
    await h.tapKey(tester, 'stageSet-a');
    await tester.enterText(
        find.descendant(
            of: find.byKey(const ValueKey('stageSetTags')),
            matching: find.byType(TextField)),
        'trees\n');
    await h.settle(tester);
    await h.tapKey(tester, 'stageSetEdit');
    expect(find.byType(StageSetEditorScreen), findsOneWidget);
    await h.save(tester);
    expect(
        (await tester
                .runAsync(() => h.stageSets.stageSet(const StageSetId('a'))))!
            .tags,
        ['trees']);
  });

  testWidgets('duplicate and edit saves a copy', (tester) async {
    await h.fill(tester);
    await saveSet(tester, 'a', title: 'Garden');
    await h.pump(tester, const Size(1366, 1024), const StageSetsTab());
    await h.tapKey(tester, 'stageSet-a');
    await h.tapKey(tester, 'stageSetDuplicate');
    expect(find.byType(StageSetEditorScreen), findsOneWidget);
    await tester.enterText(
        find.byKey(const ValueKey('stageSetTitle')), 'Garden 2');
    await h.save(tester);
    final sets = (await tester.runAsync(() => h.stageSets.stageSets()))!;
    expect({for (final s in sets) s.title}, {'Garden', 'Garden 2'});
    final copy = sets.firstWhere((s) => s.title == 'Garden 2');
    expect(copy.id, isNot(const StageSetId('a')));
    expect(copy.screens.single.figures.single.role, StageRole.actor);
  });

  // Pick mode (plan library-filter-sort, Decision 6).
  for (final (size, label) in librarySizes) {
    testWidgets(
        'pick mode: a long press picks, tags for all picked, one delete that '
        'names the stories once ($label)', (tester) async {
      await h.fill(tester);
      await saveSet(tester, 'a', title: 'Garden', tags: ['trees']);
      await saveSet(tester, 'b', title: 'Park');
      await saveSet(tester, 'c', title: 'Castle');
      const story =
          ResourceUse(ResourceRef(ResourceKind.story, 's1'), 'Dragon trip');
      final usage = FakeUsage({
        const ResourceRef(ResourceKind.stageSet, 'a'): [story],
        const ResourceRef(ResourceKind.stageSet, 'b'): [story],
      });
      await h.pump(tester, size, const StageSetsTab(),
          locale: 'en', stageSetUsage: usage);
      Future<void> tapSet(String id, {bool long = false}) async {
        final tile = find.byKey(ValueKey('stageSet-$id'));
        await tester.scrollUntilVisible(tile, 100,
            scrollable: h.scrollableOf('libraryStageSets'));
        await tester.ensureVisible(tile);
        await tester.pump();
        long ? await tester.longPress(tile) : await tester.tap(tile);
        await h.settle(tester);
      }

      await tapSet('a', long: true);
      expect(find.byKey(const ValueKey('stageSetsPickBar')), findsOneWidget);
      expect(find.byKey(const ValueKey('stageSetPicked-a')), findsOneWidget);
      await tapSet('b');
      expect(find.byKey(const ValueKey('stageSetSheetClose')), findsNothing,
          reason: 'a tap picks instead of opening the sheet');
      expect(actionLabel(tester, 'stageSetsPickDelete'), 'Delete (2)');

      await h.tapKey(tester, 'stageSetsPickTag');
      await tester.enterText(
          find.byKey(const ValueKey('tagsToAddField')), 'Summer');
      await tester.pump();
      await h.tapKey(tester, 'tagsToAddOk');
      Future<List<String>> tagsOf(String id) async =>
          (await tester.runAsync(() => h.stageSets.stageSet(StageSetId(id))))!
              .tags;
      expect(await tagsOf('a'), ['Summer', 'trees']);
      expect(await tagsOf('b'), ['Summer']);
      expect(await tagsOf('c'), isEmpty);
      expect(find.byKey(const ValueKey('stageSetsPickBar')), findsNothing);

      await h.scrollToTop(tester, 'libraryStageSets');
      await h.tapKey(tester, 'stageSetsPick');
      await tapSet('a');
      await tapSet('b');
      await h.tapKey(tester, 'stageSetsPickDelete');
      expect(find.text('Delete these 2 stage sets?'), findsOneWidget);
      final detail = tester
          .widget<Text>(find.byKey(const ValueKey('parentGateDetail')))
          .data!;
      expect('Dragon trip'.allMatches(detail), hasLength(1));
      await h.answerGate(tester);
      expect([
        for (final set in (await tester.runAsync(h.stageSets.stageSets))!)
          set.id.value
      ], [
        'c'
      ]);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('several are not deleted while nobody knows who uses them',
      (tester) async {
    await h.fill(tester);
    await saveSet(tester, 'a', title: 'Garden');
    await h.pump(tester, const Size(390, 844), const StageSetsTab(),
        locale: 'en', stageSetUsage: const UnwiredResourceUsage());
    await h.tapKey(tester, 'stageSetsPick');
    await h.tapKey(tester, 'pickBarAll');
    await h.tapKey(tester, 'stageSetsPickDelete');
    expect(find.byKey(const ValueKey('parentGate')), findsNothing);
    expect(await tester.runAsync(h.stageSets.stageSets), hasLength(1));
  });
}
