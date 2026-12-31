// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../../drawings/library_tabs/library_tab_harness.dart';
import '../../../support/finding.dart';

/// Wide stage sets (plan wide-stage-sets): the editor's path of screens and way sheet, the
/// "N screens" badge and "Play through".
void main() {
  final h = LibraryTabHarness.install();

  /// Opens [editor] from a page (saving pops it), at [size].
  Future<void> open(WidgetTester tester, Size size, StageSetEditorScreen editor,
      {String? locale}) async {
    await h.pump(
        tester,
        size,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openEditor'),
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => editor)),
                child: const Text('open'))),
        locale: locale,
        // "Play through" opens the theater, wired as the app wires it.
        extra: storyStageOverrides(const TheaterStoryStage()));
    await h.tapKey(tester, 'openEditor');
  }

  Future<StageSet> onlySet(WidgetTester tester) async =>
      (await tester.runAsync(() => h.stageSets.stageSets()))!.single;

  Future<void> addScreen(WidgetTester tester, ScreenDirection toward) async {
    await h.tapKey(tester, 'stageSetAddScreen');
    await h.tapKey(
        tester,
        switch (toward) {
          ScreenDirection.left => 'addSceneLeft',
          ScreenDirection.right => 'addSceneRight',
          _ => 'addScene-${toward.name}',
        });
    await h.tapKey(tester, 'addSceneSame');
  }

  /// Taps base [figure] in the editor's base list. The list is lazy and keeps its scroll
  /// offset (choosing a base scrolls it there), so it goes back to its start first.
  Future<void> tapBase(WidgetTester tester, String figure) async {
    final list = find.descendant(
        of: find.byKey(const ValueKey('stageSetPlates')),
        matching: find.byType(Scrollable));
    tester.state<ScrollableState>(list).position.jumpTo(0);
    await tester.pumpAndSettle();
    await h.tapKey(tester, 'stageSetBase-$figure');
  }

  int screensShown() => find
      .byWidgetPredicate((w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('stageSetScreen-'))
      .evaluate()
      .length;

  void mockTts(WidgetTester tester) {
    const tts = MethodChannel('flutter_tts');
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(tts, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(tts, null));
  }

  /// Waits (real time: painting the flat images) until the theater opens, reads its script and
  /// closes it again.
  Future<StoryScript> theaterScript(WidgetTester tester) async {
    final clock = Stopwatch()..start();
    while (find.byType(TheaterScreen).evaluate().isEmpty &&
        clock.elapsed < const Duration(seconds: 20)) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    final script =
        tester.widget<TheaterScreen>(find.byType(TheaterScreen)).script.script;
    await tester.tap(find.byKey(const ValueKey('close')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 11));
    return script;
  }

  StageSet wide(List<StageScreen> screens) => StageSet(
        id: const StageSetId('wide'),
        title: 'Journey',
        screens: screens,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );

  PlacedFigure mia({double x = 0.5}) => PlacedFigure(
      figure: FigureRef(h.figures['Mia']!.id.value),
      x: x,
      y: 0.8,
      role: StageRole.actor,
      makesSounds: true,
      name: 'Mia');

  for (final (size, label) in librarySizes) {
    testWidgets(
        'adds screens right and down, sets a way up with a repeating tile, '
        'moves a screen and saves ($label)', (tester) async {
      await h.fill(tester);
      await open(tester, size, const StageSetEditorScreen());
      final house = h.figures['House']!.id.value;
      expect(screensShown(), 1);
      expect(find.byKey(const ValueKey('stageSetDeleteScreen')), findsNothing,
          reason: 'the last screen is never deleted');
      await h.tapKey(tester, 'stageSetAdd-${h.figures['Mia']!.id.value}');

      await addScreen(tester, ScreenDirection.right);
      expect(screensShown(), 2);
      await h.tapKey(tester, 'stageSetAdd-${h.figures['Mia']!.id.value}');
      await h.tapKey(tester, 'stageSetAdd-${h.figures['Tree']!.id.value}');

      // The way into screen 2: up, past a repeating house for three screens.
      await h.tapKey(tester, 'stageSetWay-1');
      for (final direction in ScreenDirection.values) {
        expect(find.byKey(ValueKey('wayToward-${direction.name}')),
            findsOneWidget);
      }
      await h.tapKey(tester, 'wayToward-up');
      await h.tapKey(tester, 'wayTile');
      await h.tapKey(tester, 'wayTileFigure-$house');
      await h.tapKey(tester, 'wayScreensMore');
      await h.tapKey(tester, 'wayScreensMore');
      expect(saying('For 3 scenes'), findsOneWidget);
      await h.tapKey(tester, 'wayDone');

      await addScreen(tester, ScreenDirection.down);
      expect(screensShown(), 3);
      // The new screen (third) moves one place earlier; the ways stay in place.
      await h.tapKey(tester, 'stageSetMoveEarlier');
      await h.save(tester);

      final set = await onlySet(tester);
      expect(set.screens, hasLength(3));
      final [first, second, third] = set.screens;
      expect(first.way, isNull);
      expect([for (final f in first.figures) f.name], ['Mia']);
      expect(second.figures, isEmpty, reason: 'the moved new screen');
      expect(second.way!.toward, ScreenDirection.up);
      expect((second.way!.loop.single as PlateScreenBase).plate.id, house);
      expect(second.way!.loopScreens, 3);
      expect(third.way!.toward, ScreenDirection.down);
      expect([for (final f in third.figures) f.name], ['Mia', 'Tree']);
      // Three screens' flats and the plate tile's.
      expect(h.renderer.calls, 4);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in librarySizes) {
    testWidgets(
        'screens on two drawings\' plates, a plate tile, as on a device '
        '($label)', (tester) async {
      await h.fill(tester);
      final (roomPlate, sheetPlate) = (await tester.runAsync(() async => (
            await h.library.storePlate(
                h.room.id, libraryRealJpeg, const AllCutOutsRemoved()),
            await h.library.storePlate(
                h.sheet.id, libraryRealJpeg, const AllCutOutsRemoved()),
          )))!;
      final mia = h.figures['Mia']!.id.value;
      await open(tester, size, const StageSetEditorScreen());
      await tapBase(tester, roomPlate.id.value);
      await h.tapKey(tester, 'stageSetAdd-$mia');
      await addScreen(tester, ScreenDirection.right);
      await tapBase(tester, sheetPlate.id.value);
      await h.tapKey(tester, 'stageSetAdd-$mia');
      await addScreen(tester, ScreenDirection.right);
      await tapBase(tester, roomPlate.id.value);
      await h.tapKey(tester, 'stageSetWay-2');
      await h.tapKey(tester, 'wayTile');
      await h.tapKey(tester, 'wayTileFigure-${sheetPlate.id.value}');
      await h.tapKey(tester, 'wayScreensMore');
      await h.tapKey(tester, 'wayDone');
      await h.tapKey(tester, 'stageSetScreen-1');
      await h.save(tester);
      final set = await onlySet(tester);
      expect(
          [for (final s in set.screens) (s.base as PlateScreenBase).plate.id],
          [roomPlate.id.value, sheetPlate.id.value, roomPlate.id.value]);
      expect(set.screens[2].way!.loopScreens, 2);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('up to six screens; deleting asks first, then the next is shown',
      (tester) async {
    await h.fill(tester);
    await open(tester, const Size(390, 844), const StageSetEditorScreen(),
        locale: 'de');
    for (var i = 0; i < 5; i++) {
      await addScreen(
          tester, i.isEven ? ScreenDirection.right : ScreenDirection.left);
    }
    expect(screensShown(), 6);
    expect(find.byKey(const ValueKey('stageSetAddScreen')), findsNothing);
    expect(actionSaying('Szene löschen'), findsOneWidget);

    await h.tapKey(tester, 'stageSetScreen-0');
    await h.tapKey(tester, 'stageSetDeleteScreen');
    await h.tapKey(tester, 'stageSetDeleteScreenCancel');
    expect(screensShown(), 6);
    await h.tapKey(tester, 'stageSetDeleteScreen');
    await h.tapKey(tester, 'stageSetDeleteScreenConfirm');
    expect(screensShown(), 5);
    expect(find.byKey(const ValueKey('stageSetAddScreen')), findsOneWidget);
    await h.save(tester);
    final set = await onlySet(tester);
    expect(set.screens, hasLength(5));
    expect(set.screens.first.way, isNull, reason: 'the new first screen');
  });

  testWidgets('a stored wide stage set reloads and saves every screen',
      (tester) async {
    await h.fill(tester);
    final stored = (await tester.runAsync(() => h.stageSets.save(wide([
          StageScreen(base: const PaperScreenBase(), figures: [mia()]),
          StageScreen(
              base: const PaperScreenBase(),
              figures: [mia(x: 0.2)],
              way: ScreenWay(
                  toward: ScreenDirection.left,
                  loop: const [PaperScreenBase()],
                  loopScreens: 2)),
        ]))))!;
    await open(
        tester, const Size(1366, 1024), StageSetEditorScreen(stageSet: stored));
    expect(screensShown(), 2);
    await h.tapKey(tester, 'stageSetScreen-1');
    await h.tapKey(tester, 'stageSetAdd-${h.figures['Ball']!.id.value}');
    await h.save(tester);
    final set = await onlySet(tester);
    expect([for (final s in set.screens) s.id],
        [for (final s in stored.screens) s.id]);
    expect(set.screens[1].way!.loopScreens, 2);
    expect(set.screens[1].figures, hasLength(2));
  });

  testWidgets('"Play through" in the editor plays the unsaved draft',
      (tester) async {
    mockTts(tester);
    await h.fill(tester);
    await open(tester, const Size(1024, 1366), const StageSetEditorScreen());
    await h.tapKey(tester, 'stageSetAdd-${h.figures['Mia']!.id.value}');
    await addScreen(tester, ScreenDirection.right);
    await h.tapKey(tester, 'stageSetAdd-${h.figures['Mia']!.id.value}');
    await tester.tap(find.byKey(const ValueKey('stageSetPlayThrough')));
    final script = await theaterScript(tester);
    expect(script.scenes, hasLength(2));
    expect(script.cast, hasLength(1), reason: 'Mia on both screens is one');
    expect((script.scenes[1].transition as Pan).toward, StageDirection.right);
    expect(script.scenes[1].onStage.single.role, script.cast.single.id);
    expect(await tester.runAsync(() => h.stageSets.stageSets()), isEmpty,
        reason: 'nothing is saved');
  });

  for (final (size, label) in librarySizes) {
    testWidgets('the tab shows the screen count and plays through ($label)',
        (tester) async {
      mockTts(tester);
      await h.fill(tester);
      await tester.runAsync(() => h.stageSets.save(wide([
            StageScreen(base: const PaperScreenBase(), figures: [mia()]),
            StageScreen(
                base: const PaperScreenBase(),
                way: ScreenWay(toward: ScreenDirection.right)),
            StageScreen(
                base: const PaperScreenBase(),
                way: ScreenWay(toward: ScreenDirection.left)),
          ])));
      await h.pump(tester, size, const StageSetsTab(),
          extra: storyStageOverrides(const TheaterStoryStage()));
      expect(saying('3 scenes'), findsOneWidget);
      await h.tapKey(tester, 'stageSet-wide');
      await h.tapKey(tester, 'stageSetPlayThrough');
      final script = await theaterScript(tester);
      expect(script.scenes, hasLength(3));
      expect(
          [for (final s in script.scenes.skip(1)) (s.transition as Pan).toward],
          [StageDirection.right, StageDirection.left]);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a single screen has no badge; its page plays it all the same',
      (tester) async {
    await h.fill(tester);
    await tester.runAsync(() => h.stageSets.save(wide([
          StageScreen(base: const PaperScreenBase(), figures: [mia()]),
        ])));
    await h.pump(tester, const Size(390, 844), const StageSetsTab());
    expect(find.byKey(const ValueKey('stageSetScreenCount')), findsNothing);
    await h.tapKey(tester, 'stageSet-wide');
    expect(find.byKey(const ValueKey('stageSetScreenCount')), findsNothing);
    // One play button on every stage set's page (round 5, R5-13).
    expect(find.byKey(const ValueKey('stageSetPlayThrough')), findsOneWidget);
  });
}
