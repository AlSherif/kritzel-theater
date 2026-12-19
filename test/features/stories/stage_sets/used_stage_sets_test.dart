// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_tab.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:material_ui/material_ui.dart';

import '../../drawings/library_tabs/library_tab_harness.dart';
import '../../../support/fake_usage.dart';

ResourceUse _story(String id, String title) =>
    ResourceUse(ResourceRef(ResourceKind.story, id), title);

const _screenRef = ResourceRef(ResourceKind.screen, 'castle/sc1');
const _setRef = ResourceRef(ResourceKind.stageSet, 'castle');

void main() {
  final h = LibraryTabHarness.install();
  late FakeUsage usage;

  setUp(() => usage = FakeUsage({
        _screenRef: [_story('a', 'Dragon trip'), _story('b', 'Bedtime')],
        _setRef: [_story('a', 'Dragon trip'), _story('b', 'Bedtime')],
      }));

  /// The castle: screen sc1 with Mia (used by two stories), screen sc2 (used by none).
  Future<StageSet> saveCastle(WidgetTester tester) async {
    await h.fill(tester);
    return (await tester.runAsync(() => h.stageSets.save(StageSet(
          id: const StageSetId('castle'),
          title: 'Castle',
          screens: [
            StageScreen(
                id: const ScreenId('sc1'),
                base: const PaperScreenBase(),
                figures: [
                  PlacedFigure(
                      figure: FigureRef(h.figures['Mia']!.id.value),
                      x: 0.5,
                      y: 0.8,
                      role: StageRole.actor,
                      makesSounds: true),
                ]),
            StageScreen(
                id: const ScreenId('sc2'),
                base: const PaperScreenBase(),
                way: ScreenWay(toward: ScreenDirection.right)),
          ],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ))))!;
  }

  Future<void> open(WidgetTester tester, Size size, StageSet set,
      {String? locale}) async {
    await h.pump(
        tester,
        size,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openEditor'),
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => StageSetEditorScreen(stageSet: set))),
                child: const Text('open'))),
        locale: locale,
        extra: [stageSetUsageProvider.overrideWithValue(usage)]);
    await h.tapKey(tester, 'openEditor');
  }

  /// Removes Mia from the selected screen.
  Future<void> removeMia(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('stageSetFigure-0')));
    await h.settle(tester);
    await h.tapKey(tester, 'stageSetRemove');
  }

  Future<void> tapSave(WidgetTester tester) async {
    await h.tapKey(tester, 'stageSetSave');
  }

  /// Taps [key] in a dialog that ends the save, then waits until the editor has closed.
  Future<void> finishSave(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    final editor = find.byType(StageSetEditorScreen);
    for (var i = 0; i < 200 && editor.evaluate().isNotEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await h.settle(tester);
  }

  Future<List<StageSet>> stored(WidgetTester tester) async =>
      (await tester.runAsync(() => h.stageSets.stageSets()))!;

  for (final (size, label) in librarySizes) {
    for (final (locale, overwrite, copy) in [
      ('en', 'Overwrite (2 stories play the change)', 'Save as a new copy'),
      (
        'de',
        'Überschreiben (2 Geschichten spielen die Änderung)',
        'Als neue Kopie speichern'
      ),
    ]) {
      testWidgets(
          'changing a screen stories play asks; "Overwrite" saves over it '
          '($label, $locale)', (tester) async {
        final castle = await saveCastle(tester);
        await open(tester, size, castle, locale: locale);
        await removeMia(tester);
        await tapSave(tester);
        expect(
            find.byKey(const ValueKey('stageSetUsedDialog')), findsOneWidget);
        expect(find.text(overwrite), findsOneWidget);
        expect(find.text(copy), findsOneWidget);
        expect(usage.asked, [_screenRef]);
        await finishSave(tester, 'stageSetOverwrite');
        final sets = await stored(tester);
        expect(sets, hasLength(1));
        expect(sets.single.screens.first.figures, isEmpty);
        expect(find.byType(StageSetEditorScreen), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
      '"Save as a new copy" saves the edited version under a new name; the '
      'original stays', (tester) async {
    final castle = await saveCastle(tester);
    await open(tester, const Size(390, 844), castle);
    await removeMia(tester);
    await tapSave(tester);
    await h.tapKey(tester, 'stageSetSaveAsCopy');
    await tester.enterText(
        find.byKey(const ValueKey('layoutNameField')), 'Castle at night');
    await finishSave(tester, 'layoutNameOk');
    final sets = await stored(tester);
    expect(sets, hasLength(2));
    final original =
        sets.singleWhere((s) => s.id == const StageSetId('castle'));
    final made = sets.singleWhere((s) => s.id != const StageSetId('castle'));
    expect(original.title, 'Castle');
    expect(original.screens.first.figures, hasLength(1));
    expect(made.title, 'Castle at night');
    expect(made.screens, hasLength(2));
    expect(made.screens.first.figures, isEmpty);
    expect(find.byType(StageSetEditorScreen), findsNothing);
  });

  testWidgets('cancelling the question or the name keeps the editor open',
      (tester) async {
    final castle = await saveCastle(tester);
    await open(tester, const Size(1366, 1024), castle);
    await removeMia(tester);
    await tapSave(tester);
    await h.tapKey(tester, 'stageSetUsedCancel');
    expect(find.byType(StageSetEditorScreen), findsOneWidget);
    await tapSave(tester);
    await h.tapKey(tester, 'stageSetSaveAsCopy');
    await tester.tap(find.text('Cancel'));
    await h.settle(tester);
    expect(find.byType(StageSetEditorScreen), findsOneWidget);
    final sets = await stored(tester);
    expect(sets.single.screens.first.figures, hasLength(1));
  });

  testWidgets(
      'a new title, or a change of a screen no story plays, saves without '
      'asking', (tester) async {
    final castle = await saveCastle(tester);
    await open(tester, const Size(390, 844), castle);
    await tester.enterText(
        find.byKey(const ValueKey('stageSetTitle')), 'Big castle');
    await h.save(tester);
    expect(find.byKey(const ValueKey('stageSetUsedDialog')), findsNothing);
    expect((await stored(tester)).single.title, 'Big castle');

    await open(tester, const Size(390, 844), (await stored(tester)).single);
    await h.tapKey(tester, 'stageSetScreen-1');
    await h.tapKey(tester, 'stageSetAdd-${h.figures['Ball']!.id.value}');
    await h.save(tester);
    expect(find.byKey(const ValueKey('stageSetUsedDialog')), findsNothing);
    expect((await stored(tester)).single.screens[1].figures, hasLength(1));
  });

  testWidgets(
      'a placed figure deleted in the library is no change: a new title '
      'saves without asking', (tester) async {
    final castle = await saveCastle(tester);
    final withGone = castle.withChanges(screens: [
      castle.screens.first.withChanges(figures: [
        ...castle.screens.first.figures,
        PlacedFigure(
            figure: const FigureRef('gone'),
            x: 0.2,
            y: 0.8,
            role: StageRole.movable,
            makesSounds: false),
      ]),
      ...castle.screens.skip(1),
    ]);
    await tester.runAsync(() => h.stageSets.save(withGone));
    await open(tester, const Size(390, 844), withGone);
    await tester.enterText(
        find.byKey(const ValueKey('stageSetTitle')), 'Big castle');
    await h.save(tester);
    expect(find.byKey(const ValueKey('stageSetUsedDialog')), findsNothing);
    final saved = (await stored(tester)).single;
    expect(saved.title, 'Big castle');
    expect(saved.screens.first.figures, hasLength(1));
  });

  testWidgets('deleting a screen stories play names them first',
      (tester) async {
    final castle = await saveCastle(tester);
    await open(tester, const Size(390, 844), castle);
    await h.tapKey(tester, 'stageSetScreen-0');
    await h.tapKey(tester, 'stageSetDeleteScreen');
    expect(
        tester
            .widget<Text>(
                find.byKey(const ValueKey('stageSetDeleteScreenUsedBy')))
            .data,
        'Used in “Dragon trip” and “Bedtime”.');
    await h.tapKey(tester, 'stageSetDeleteScreenCancel');
    await h.tapKey(tester, 'stageSetScreen-1');
    await h.tapKey(tester, 'stageSetDeleteScreen');
    expect(
        find.byKey(const ValueKey('stageSetDeleteScreenUsedBy')), findsNothing);
  });

  for (final (size, label) in librarySizes) {
    testWidgets('deleting a stage set stories play names them ($label)',
        (tester) async {
      await saveCastle(tester);
      await h.pump(tester, size, const StageSetsTab(),
          locale: 'de',
          extra: [stageSetUsageProvider.overrideWithValue(usage)]);
      await h.tapKey(tester, 'stageSet-castle');
      await h.tapKey(tester, 'stageSetDelete');
      expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
      expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('parentGateDetail')))
              .data,
          'Verwendet in „Dragon trip“ und „Bedtime“.');
      await h.holdGate(tester, const Duration(seconds: 3));
      expect(await stored(tester), isEmpty);
    });
  }
}
