// SPDX-License-Identifier: AGPL-3.0-or-later

// "Balance sizes" in the stage set editor (plan figure-balancing, T3), at phone and tablet
// sizes: it balances the open screen, its snack bar's "Undo" puts the screen back, and it is
// disabled for a screen without an actor; a screen that changed while it worked is left alone.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/balance_figures.dart'
    show BalanceTuning;
import 'package:kritzel_theater/features/stories/stage_sets/domain/balance_screen_use_case.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/balance_button.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import '../../drawings/library_tabs/library_tab_harness.dart';
import '../../../support/look_app.dart';
import '../../../support/finding.dart';

void main() {
  final h = LibraryTabHarness.install();

  StageScreen screenOf(WidgetTester tester) => tester
      .widget<StageSetCanvas>(find.descendant(
          of: find.byKey(const ValueKey('stageSetCanvas')),
          matching: find.byType(StageSetCanvas)))
      .screen;

  /// A new draft with [figures] on paper, opened in the editor at [size].
  Future<void> open(WidgetTester tester, Size size,
      List<(String name, StageRole role, double scale)> figures) async {
    final now = DateTime.utc(2026, 12, 28);
    final draft = StageSet(
      id: const StageSetId('draft-balance'),
      screens: [
        StageScreen(
          base: const PaperScreenBase(SolidFill(0xFF88CC66)),
          figures: [
            for (final (i, (name, role, scale)) in figures.indexed)
              PlacedFigure(
                id: PlacedFigureId('placed-$i'),
                figure: FigureRef(h.figures[name]!.id.value),
                x: 0.3 + 0.3 * i,
                y: 0.9,
                scale: scale,
                role: role,
                makesSounds: role == StageRole.actor,
                name: name,
              ),
          ],
        ),
      ],
      createdAt: now,
      updatedAt: now,
    );
    await h.pump(
        tester,
        size,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openEditor'),
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) =>
                            StageSetEditorScreen.fromImage(draft: draft))),
                child: const Text('open'))));
    await h.tapKey(tester, 'openEditor');
  }

  bool enabled(WidgetTester tester) => actionEnabled(tester, 'stageSetBalance');

  for (final (size, label) in librarySizes) {
    testWidgets('balances the open screen; Undo puts it back ($label)',
        (tester) async {
      await h.fill(tester);
      // Mia drawn far too tall, the ball a prop.
      await open(tester, size, [
        ('Mia', StageRole.actor, 2.6),
        ('Ball', StageRole.movable, 1.0),
      ]);
      final before = screenOf(tester).figures;
      expect(enabled(tester), isTrue);
      await h.tapKey(tester, 'stageSetBalance');
      expect(find.byKey(const ValueKey('stageSetBalanced')), findsOneWidget);
      final [mia, ball] = screenOf(tester).figures;
      expect(mia.scale * StageFrame.figureHeightShare,
          closeTo(BalanceTuning.maxHeight, 1e-9));
      expect(ball.scale, lessThan(1.0), reason: 'the prop follows the cast');
      expect((mia.id, ball.id), (before[0].id, before[1].id));

      // Undo puts the screen back.
      await h.tapKey(tester, 'stageSetBalanceUndo');
      expect([for (final f in screenOf(tester).figures) f.scale], [2.6, 1.0]);

      // Balanced twice: the second time nothing changes.
      await h.tapKey(tester, 'stageSetBalance');
      final balanced = screenOf(tester).figures;
      await h.tapKey(tester, 'stageSetBalance');
      expect(find.byKey(const ValueKey('stageSetBalancedAlready')),
          findsOneWidget);
      expect([for (final f in screenOf(tester).figures) f.scale],
          [for (final f in balanced) f.scale]);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in librarySizes) {
    testWidgets('disabled for a screen without an actor ($label)',
        (tester) async {
      await h.fill(tester);
      await open(tester, size, [('Ball', StageRole.movable, 2.0)]);
      expect(find.byKey(const ValueKey('stageSetBalance')), findsOneWidget);
      expect(enabled(tester), isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a screen that changed while it worked is left as it is',
      (tester) async {
    await h.fill(tester);
    final mia = h.figures['Mia']!;
    StageScreen screen(double scale, {int count = 1}) => StageScreen(
          base: const PaperScreenBase(SolidFill(0xFF88CC66)),
          figures: [
            for (var i = 0; i < count; i++)
              PlacedFigure(
                id: PlacedFigureId('placed-$i'),
                figure: FigureRef(mia.id.value),
                x: 0.3 + 0.3 * i,
                y: 0.9,
                scale: scale,
                role: StageRole.actor,
                makesSounds: true,
                name: 'Mia',
              ),
          ],
        );
    final catalog = _SlowCatalog();
    final shown = ValueNotifier(screen(2.6, count: 2));
    final applied = <StageScreen>[];
    await tester.pumpWidget(lookScoped(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: ValueListenableBuilder(
          valueListenable: shown,
          builder: (context, value, child) => BalanceSizesButton(
            screen: value,
            figures: {mia.id: mia},
            balance: BalanceScreen(catalog),
            onBalanced: (from, balanced) {
              applied.add(from);
              return () {};
            },
          ),
        ),
      ),
    )));
    await tester.tap(find.byKey(const ValueKey('stageSetBalance')));
    await tester.pump();
    // Another scene (one figure fewer) opens while the size classes are read.
    shown.value = screen(1.0);
    await tester.pump();
    catalog.gate.complete();
    await tester.pumpAndSettle();
    expect(applied, isEmpty);
    expect(find.byKey(const ValueKey('stageSetBalanced')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

/// A catalog whose size class reads wait for [gate] (only those are used here).
class _SlowCatalog implements FigureCatalog {
  final gate = Completer<void>();

  @override
  Future<FigureMetadata?> figureMetadata(FigureId id) async {
    await gate.future;
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
