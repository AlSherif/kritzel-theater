// SPDX-License-Identifier: AGPL-3.0-or-later

// Start sizes (plan stage-set-drafts, T2): a figure placed from the chooser starts at a height
// from its size class.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/start_size.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../drawings/library_tabs/library_tab_harness.dart';

void main() {
  group('startScale', () {
    test('a size class gives its share of the stage over the base height', () {
      double live(StartSize? s) =>
          startScale(s, baseHeightShare: 0.35, live: true);
      double painted(StartSize? s) =>
          startScale(s, baseHeightShare: 0.35, live: false);
      expect(live(null), 1);
      expect(live(StartSize.medium), closeTo(1, 1e-9));
      expect(live(StartSize.large), closeTo(0.55 / 0.35, 1e-9));
      expect(live(StartSize.small), closeTo(0.22 / 0.35, 1e-9));
      // Live and painted figures share the range 0.1..3.0 (ADR-0022): no clamping here.
      expect(live(StartSize.tiny), closeTo(0.12 / 0.35, 1e-9));
      expect(live(StartSize.huge), closeTo(0.8 / 0.35, 1e-9));
      expect(startScale(StartSize.huge, baseHeightShare: 0.2, live: true),
          StageSetLimits.maxLiveScale);
      expect(painted(StartSize.tiny), closeTo(0.12 / 0.35, 1e-9));
      expect(painted(StartSize.huge), closeTo(0.8 / 0.35, 1e-9));
    });

    test('every size class has a start height, growing with the size', () {
      final shares = [for (final s in StartSize.values) startHeightShares[s]!];
      expect(shares, [...shares]..sort());
      expect(StartSize.values.map((s) => s.name),
          SizeClass.values.map((s) => s.name));
    });

    test('a size class maps to the start size of its name', () {
      for (final size in SizeClass.values) {
        expect(startSizeOf(size.name)!.name, size.name);
      }
      expect(startSizeOf(null), isNull);
      expect(startSizeOf('gigantic'), isNull, reason: 'a newer name');
    });

    test('a plate starts at 1, any other figure at its size class', () {
      double placed({required bool plate, String? size, bool live = true}) =>
          placedStartScale(
              plate: plate, sizeClass: size, baseHeightShare: 0.35, live: live);
      expect(placed(plate: true, size: 'huge', live: false), 1);
      expect(placed(plate: false, size: 'large'), closeTo(0.55 / 0.35, 1e-9));
      expect(placed(plate: false), 1);
      expect(placed(plate: false, size: 'huge', live: false),
          closeTo(0.8 / 0.35, 1e-9));
    });
  });

  final h = LibraryTabHarness.install();

  Future<void> sizeOf(WidgetTester tester, String name, SizeClass size) =>
      tester.runAsync(() => h.library.setFigureDescription(h.figures[name]!.id,
          FigureDescription(sizeClass: size, source: DescriptionSource.ai),
          byFamily: false));

  for (final (size, label) in librarySizes) {
    testWidgets(
        'the chooser places a figure at its size class; without one at 1 '
        '($label)', (tester) async {
      await h.fill(tester);
      await sizeOf(tester, 'Mia', SizeClass.large);
      await sizeOf(tester, 'House', SizeClass.huge);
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
      await h.tapKey(tester, 'stageSetAdd-${h.figures['Mia']!.id.value}');
      await h.tapKey(tester, 'stageSetAdd-${h.figures['House']!.id.value}');
      await h.tapKey(tester, 'stageSetAdd-${h.figures['Ball']!.id.value}');
      await h.save(tester);
      final set =
          (await tester.runAsync(() => h.stageSets.stageSets()))!.single;
      final [mia, house, ball] = set.screens.single.figures;
      expect(mia.scale, closeTo(0.55 / 0.35, 1e-9), reason: 'large, live');
      // The house is fixed (painted): huge reaches 0.8 of the stage height.
      expect(house.scale, closeTo(0.8 / 0.35, 1e-9));
      expect(ball.scale, 1, reason: 'no size class');
      expect(tester.takeException(), isNull);
    });
  }
}
