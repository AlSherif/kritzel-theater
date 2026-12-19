// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_from_image_screen.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:material_ui/material_ui.dart';

import '../../drawings/library_tabs/library_tab_harness.dart';

void main() {
  final h = LibraryTabHarness.install();

  Future<void> open(WidgetTester tester, Size size) async {
    await h.pump(
        tester,
        size,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openEditor'),
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const StageSetEditorScreen())),
                child: const Text('open'))));
    await h.tapKey(tester, 'openEditor');
  }

  Future<List<Figure>> platesOf(WidgetTester tester, DrawingId drawing) async {
    final figures = (await tester.runAsync(
        () => h.library.figures(drawing: drawing, withPlates: true)))!;
    return [
      for (final f in figures)
        if (f.isPlate) f
    ];
  }

  Future<void> addScene(WidgetTester tester) async {
    final add = find.byKey(const ValueKey('stageSetAddScreen'));
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await h.tapKey(tester, 'stageSetAddScreen');
    expect(find.byKey(const ValueKey('addSceneDialog')), findsOneWidget);
  }

  /// Taps [key] in the dialog, scrolling it into view first.
  Future<void> tapIn(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
    await h.tapKey(tester, key);
  }

  for (final (size, label) in librarySizes) {
    testWidgets(
        'each source adds a scene: same background, a figure by role, an '
        'image ($label)', (tester) async {
      await h.fill(tester);
      await open(tester, size);

      // Closing adds nothing.
      await addScene(tester);
      await h.tapKey(tester, 'addSceneClose');
      expect(find.byKey(const ValueKey('stageSetScreen-1')), findsNothing);

      // Same background, to the left.
      await addScene(tester);
      await tapIn(tester, 'addSceneLeft');
      await tapIn(tester, 'addSceneSame');
      expect(find.byKey(const ValueKey('addSceneDialog')), findsNothing);
      expect(find.byKey(const ValueKey('stageSetScreen-1')), findsOneWidget);

      // A figure, filtered to the fixed ones: the Tree.
      await addScene(tester);
      await tapIn(tester, 'addSceneFigure');
      await tapIn(tester, 'addSceneFigureRole-fixed');
      final mia = h.figures['Mia']!.id.value;
      expect(find.byKey(ValueKey('addSceneFigure-$mia')), findsNothing);
      await tapIn(tester, 'addSceneFigure-${h.figures['Tree']!.id.value}');

      // An image: the room with Mia taken out; back on that screen returns to the dialog.
      await addScene(tester);
      await tapIn(tester, 'addSceneImage');
      await tapIn(tester, 'addSceneImage-${h.room.id.value}');
      expect(find.byType(StageSetFromImageScreen), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await h.settle(tester);
      expect(find.byKey(const ValueKey('addSceneDialog')), findsOneWidget);
      await tapIn(tester, 'addSceneImage-${h.room.id.value}');
      await h.tapKey(tester, 'chooserFigure-$mia');
      await h.tapKey(tester, 'fromImageNext');
      expect(find.byKey(const ValueKey('addSceneDialog')), findsNothing);
      final [plate] = await platesOf(tester, h.room.id);

      await h.save(tester);
      final set =
          (await tester.runAsync(() => h.stageSets.stageSets()))!.single;
      // New scenes go after the current one: paper, same (left), Tree, room plate (right).
      expect([
        for (final s in set.screens) s.way?.toward
      ], [
        null,
        ScreenDirection.left,
        ScreenDirection.right,
        ScreenDirection.right,
      ]);
      // The same paper as the first scene.
      final [first, same] = [
        for (final screen in set.screens.take(2))
          (screen.base as PaperScreenBase).fill as GradientFill
      ];
      expect(
          (same.topArgb, same.bottomArgb), (first.topArgb, first.bottomArgb));
      expect((set.screens[2].base as PlateScreenBase).plate.id,
          h.figures['Tree']!.id.value);
      expect((set.screens[3].base as PlateScreenBase).plate.id, plate.id.value);
      expect([for (final f in set.screens[3].figures) f.name], ['Mia']);
      // The fixture images are not real images: drop their decoding errors.
      tester.takeException();
    });
  }

  testWidgets('a plate made in the dialog goes when the editor is left unsaved',
      (tester) async {
    await h.fill(tester);
    await open(tester, const Size(1366, 1024));
    await addScene(tester);
    await tapIn(tester, 'addSceneImage');
    await tapIn(tester, 'addSceneImage-${h.room.id.value}');
    await h.tapKey(tester, 'chooserFigure-${h.figures['Mia']!.id.value}');
    await h.tapKey(tester, 'fromImageNext');
    expect(await platesOf(tester, h.room.id), hasLength(1));
    await tester.tap(find.byType(BackButton));
    await h.settle(tester);
    await h.tapKey(tester, 'stageSetLeaveDiscard');
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
    }
    expect(await platesOf(tester, h.room.id), isEmpty);
    tester.takeException();
  });

  testWidgets('the dialog is German, full screen on a phone', (tester) async {
    await h.fill(tester);
    await h.pump(
        tester,
        const Size(390, 844),
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openEditor'),
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const StageSetEditorScreen())),
                child: const Text('open'))),
        locale: 'de');
    await h.tapKey(tester, 'openEditor');
    await addScene(tester);
    for (final text in [
      'Szene hinzufügen',
      'Gleicher Hintergrund',
      'Eine Figur',
      'Aus einem Bild',
    ]) {
      expect(find.text(text), findsWidgets);
    }
    expect(tester.getSize(find.byKey(const ValueKey('addSceneDialog'))).width,
        greaterThan(380));
  });
}
