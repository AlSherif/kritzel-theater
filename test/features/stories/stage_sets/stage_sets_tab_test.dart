// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/finding.dart';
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
    testWidgets('lists stage sets; the sheet offers its actions ($label)',
        (tester) async {
      await h.fill(tester);
      await saveSet(tester, 'a', title: 'Garden');
      StageSetId? tried;
      await h.pump(tester, size, StageSetsTab(onTry: (_, id) => tried = id));
      expect(find.byKey(const ValueKey('newStageSet')), findsOneWidget);
      expect(find.text('Garden'), findsOneWidget);
      await h.tapKey(tester, 'stageSet-a');
      for (final key in [
        'stageSetTags',
        'stageSetTry',
        'stageSetEdit',
        'stageSetDuplicate',
        'stageSetRename',
        'stageSetDelete',
      ]) {
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
      }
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
      // Without its callback there is none.
      await h.pump(tester, size, const StageSetsTab());
      await h.tapKey(tester, 'stageSet-a');
      expect(find.byKey(const ValueKey('stageSetMakeStory')), findsNothing);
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
    expect(find.text('Park'), findsOneWidget);

    await h.tapKey(tester, 'stageSet-a');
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
}
