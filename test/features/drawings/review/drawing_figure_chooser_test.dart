// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:material_ui/material_ui.dart';

import '../library_tabs/library_tab_harness.dart';

void main() {
  final h = LibraryTabHarness.install();

  /// A drawing (300 × 200) with a big Hill and a small Bird on it (overlapping boxes), and a
  /// Cloud beside them.
  Future<(Drawing, List<Figure>)> fill(WidgetTester tester) async {
    late Drawing drawing;
    late List<Figure> figures;
    await tester.runAsync(() async {
      drawing = await h.library.addDrawing(libraryTestJpeg);
      FigureDraft draft(String name, PixelBox box) => FigureDraft(
            spritePng: libraryTestPng,
            maskPng: libraryTestPng,
            box: box,
            defaultRole: DefaultRole.fixed,
            name: name,
          );
      figures = await h.library.saveFigures(drawing.id, [
        draft('Hill', PixelBox(x: 0, y: 60, width: 200, height: 140)),
        draft('Bird', PixelBox(x: 60, y: 100, width: 20, height: 20)),
        draft('Cloud', PixelBox(x: 220, y: 10, width: 70, height: 40)),
      ]);
    });
    return (drawing, figures);
  }

  /// A chooser that toggles its marks itself, filling the page.
  Widget chooser(Drawing drawing, List<Figure> figures, List<FigureId> taps) =>
      _Marking(drawing: drawing, figures: figures, taps: taps);

  for (final (size, label) in librarySizes) {
    testWidgets('numbers and outlines every cut-out; taps toggle ($label)',
        (tester) async {
      final (drawing, figures) = await fill(tester);
      final taps = <FigureId>[];
      await h.pump(tester, size, chooser(drawing, figures, taps));
      final [hill, bird, cloud] = figures;
      for (final (i, f) in figures.indexed) {
        final number = find.byKey(ValueKey('chooserNumber-${f.id.value}'));
        expect(number, findsOneWidget);
        expect(find.descendant(of: number, matching: find.text('${i + 1}')),
            findsOneWidget);
        // A small badge, not a block over the part (usability review U4).
        final badge = tester.getSize(number);
        expect(badge.width, lessThan(40));
        expect(badge.height, lessThan(40));
      }
      // Every mask was read for its outline.
      expect(h.cutter.reads, 3);
      expect(
          find.byKey(const ValueKey('figureChooserOutlines')), findsOneWidget);

      // The drawing is contained: the cloud's target lies right of the hill's.
      final hillRect = tester
          .getRect(find.byKey(ValueKey('chooserFigure-${hill.id.value}')));
      final cloudRect = tester
          .getRect(find.byKey(ValueKey('chooserFigure-${cloud.id.value}')));
      expect(cloudRect.left, greaterThan(hillRect.right));
      expect(hillRect.width / hillRect.height, closeTo(200 / 140, 0.01));

      // The bird lies on the hill: a tap on it toggles the bird, beside it the hill.
      final birdRect = tester
          .getRect(find.byKey(ValueKey('chooserFigure-${bird.id.value}')));
      expect(birdRect.width, greaterThanOrEqualTo(32));
      await tester.tapAt(birdRect.center);
      await tester.pump();
      await tester.tapAt(Offset(hillRect.right - 8, hillRect.bottom - 8));
      await tester.pump();
      await tester.tapAt(cloudRect.center);
      await tester.pump();
      expect(taps, [bird.id, hill.id, cloud.id]);

      // Marked ones are drawn hatched (and selected for semantics); a second tap unmarks.
      bool selected(Figure f) => tester
          .widget<Semantics>(find
              .descendant(
                  of: find.byKey(ValueKey('chooserFigure-${f.id.value}')),
                  matching: find.byType(Semantics))
              .first)
          .properties
          .selected!;
      expect([for (final f in figures) selected(f)], [true, true, true]);
      await tester.tapAt(birdRect.center);
      await tester.pump();
      expect([for (final f in figures) selected(f)], [true, false, true]);
      expect(tester.takeException(), isNull);
    });
  }
}

/// Holds the marks of a [DrawingFigureChooser] and records its taps.
class _Marking extends StatefulWidget {
  const _Marking(
      {required this.drawing, required this.figures, required this.taps});

  final Drawing drawing;
  final List<Figure> figures;
  final List<FigureId> taps;

  @override
  State<_Marking> createState() => _MarkingState();
}

class _MarkingState extends State<_Marking> {
  var _marked = <FigureId>{};

  @override
  Widget build(BuildContext context) => DrawingFigureChooser(
        drawing: widget.drawing,
        figures: widget.figures,
        marked: _marked,
        onToggle: (id) {
          widget.taps.add(id);
          setState(() => _marked = _marked.contains(id)
              ? ({..._marked}..remove(id))
              : {..._marked, id});
        },
      );
}
