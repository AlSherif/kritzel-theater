// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'dart:typed_data';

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
        expect(badge.width, lessThan(44));
        expect(badge.height, lessThan(44));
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

  // Usability U33: an L-shaped figure whose box holds its neighbour (they touch), and a tiny
  // third one.
  for (final (size, label) in librarySizes) {
    testWidgets(
        'a number lies inside its own figure, never on the neighbour; a tiny '
        'figure gets its number beside it ($label)', (tester) async {
      // The L: its left column and its bottom row, 60 × 60 for a box of 120 × 120.
      final corner = Uint8List(60 * 60);
      for (var y = 0; y < 60; y++) {
        for (var x = 0; x < 60; x++) {
          if (x < 20 || y >= 40) corner[y * 60 + x] = 255;
        }
      }
      // The mask files differ in their last byte (after the PNG's end), which names the mask.
      Uint8List file(int n) => Uint8List.fromList([...libraryTestPng, n]);
      h.cutter.maskOf = (png) => switch (png.last) {
            1 => Mask(60, 60, corner),
            _ => Mask(4, 4, Uint8List(16)..fillRange(0, 16, 255)),
          };
      addTearDown(() => h.cutter.maskOf = null);
      late Drawing drawing;
      late List<Figure> figures;
      await tester.runAsync(() async {
        drawing = await h.library.addDrawing(libraryTestJpeg);
        FigureDraft draft(String name, PixelBox box, int mask) => FigureDraft(
            spritePng: libraryTestPng,
            maskPng: file(mask),
            box: box,
            defaultRole: DefaultRole.fixed,
            name: name);
        figures = await h.library.saveFigures(drawing.id, [
          draft('Corner', PixelBox(x: 20, y: 40, width: 120, height: 120), 1),
          // in the L's inner corner, touching both of its arms
          draft('Block', PixelBox(x: 60, y: 40, width: 80, height: 80), 2),
          draft('Dot', PixelBox(x: 250, y: 20, width: 8, height: 8), 3),
        ]);
      });
      await h.pump(tester, size, chooser(drawing, figures, []));
      await tester.pumpAndSettle();
      expect(h.cutter.reads, 3);
      final [l, block, dot] = figures;
      Rect badge(Figure f) =>
          tester.getRect(find.byKey(ValueKey('chooserNumber-${f.id.value}')));
      Rect box(Figure f) =>
          tester.getRect(find.byKey(ValueKey('chooserFigure-${f.id.value}')));

      // The L's number: inside the L's own shape (its left column or its bottom row), and
      // nowhere on the block in its corner.
      final lBox = box(l), at = badge(l).center;
      final rx = (at.dx - lBox.left) / lBox.width,
          ry = (at.dy - lBox.top) / lBox.height;
      expect(rx < 1 / 3 || ry > 2 / 3, isTrue,
          reason: 'at ($rx, $ry) of the L\'s box');
      expect(rx >= 0 && rx <= 1 && ry >= 0 && ry <= 1, isTrue);
      expect(badge(l).overlaps(box(block)), isFalse,
          reason: '${badge(l)} on the block ${box(block)}');
      // The block's number: in the block.
      expect(box(block).contains(badge(block).center), isTrue);
      expect(badge(block).overlaps(badge(l)), isFalse);

      // The dot is smaller than a number: the number stands beside it, on no figure, on
      // screen, and the dot stays free to tap.
      final screen = Offset.zero & size;
      expect(
          badge(dot).overlaps(
              Rect.fromCenter(center: box(dot).center, width: 8, height: 8)),
          isFalse);
      for (final f in [l, block]) {
        expect(badge(dot).overlaps(box(f)), isFalse);
      }
      expect(screen.contains(badge(dot).topLeft), isTrue);
      expect(screen.contains(badge(dot).bottomRight), isTrue);
      // Numbers take no taps: a tap on the L's number marks the L.
      final taps = <FigureId>[];
      await h.pump(tester, size, chooser(drawing, figures, taps));
      await tester.pumpAndSettle();
      await tester.tapAt(badge(l).center);
      await tester.pump();
      expect(taps, [l.id]);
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
