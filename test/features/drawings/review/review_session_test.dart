// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure_orientation.dart';
import 'package:kritzel_theater/features/drawings/library/domain/ids.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask_ops.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';

import '../../../support/masks.dart';

const w = 100, h = 80;

ReviewFigure fig(int key, Mask mask,
        {DefaultRole role = DefaultRole.actor, bool fromSplit = false}) =>
    ReviewFigure(key: key, mask: mask, defaultRole: role, fromSplit: fromSplit);

void main() {
  group('presortDefaultRole', () {
    DefaultRole kindOf(int x, int y, int bw, int bh, {int? area}) =>
        presortDefaultRole(
            box: PixelBox(x: x, y: y, width: bw, height: bh),
            area: area ?? bw * bh,
            drawingWidth: 1000,
            drawingHeight: 1000);

    test('stroke-like, a wide band or ground → background element', () {
      // A hill line: a fifth of its box filled at most.
      expect(kindOf(100, 500, 400, 100, area: 7000), DefaultRole.fixed);
      // A branch across the sheet.
      expect(kindOf(20, 700, 900, 150), DefaultRole.fixed);
      // Ground along the bottom edge.
      expect(kindOf(100, 800, 400, 195), DefaultRole.fixed);
    });

    test('tall figures and people at the bottom edge stay actors (U5)', () {
      // The tallest person of the family photo, and a princess standing on the edge.
      expect(kindOf(20, 0, 240, 720, area: 64000), DefaultRole.actor);
      expect(kindOf(300, 450, 480, 550, area: 116000), DefaultRole.actor);
      // An owl filling the whole sheet.
      expect(kindOf(10, 10, 980, 980, area: 596000), DefaultRole.actor);
      // A stick figure: thin lines, a tenth of its tall box.
      expect(kindOf(400, 300, 150, 400, area: 6000), DefaultRole.actor);
      // A small stick figure is a prop like any small part.
      expect(kindOf(400, 300, 50, 120, area: 600), DefaultRole.movable);
    });

    test('small → prop, else actor', () {
      expect(kindOf(100, 100, 100, 100, area: 9000), DefaultRole.movable);
      expect(kindOf(100, 100, 200, 300), DefaultRole.actor);
    });

    test('exact thresholds stay on the smaller side', () {
      expect(kindOf(0, 0, 200, 150, area: 30000), DefaultRole.actor);
      expect(kindOf(0, 0, 850, 100), DefaultRole.actor);
      expect(kindOf(0, 0, 400, 500, area: 40000), DefaultRole.actor);
    });

    test('a new figure gets the pre-sorted default role; actors make sounds',
        () {
      final figure = ReviewFigure.suggested(3, rect(w, h, 10, 10, 40, 50));
      expect(figure.defaultRole, DefaultRole.actor);
      expect(figure.makesSounds, isTrue);
      final small = ReviewFigure.suggested(4, rect(w, h, 0, 0, 5, 5));
      expect(small.defaultRole, DefaultRole.movable);
      expect(small.makesSounds, isFalse);
    });
  });

  group('ReviewHistory', () {
    test('undo, redo and a new step dropping redo', () {
      final history = ReviewHistory(0);
      expect(history.canUndo, isFalse);
      history
        ..push(1)
        ..push(2);
      history.undo();
      expect(history.current, 1);
      expect(history.canRedo, isTrue);
      history.redo();
      expect(history.current, 2);
      history
        ..undo()
        ..push(3);
      expect(history.canRedo, isFalse);
      history.undo();
      expect(history.current, 1);
    });

    test('keeps the newest steps up to the limit (at least 30)', () {
      expect(reviewUndoSteps, greaterThanOrEqualTo(30));
      final history = ReviewHistory(0, limit: 30);
      for (var i = 1; i <= 40; i++) {
        history.push(i);
      }
      var undos = 0;
      while (history.canUndo) {
        history.undo();
        undos++;
      }
      expect(undos, 30);
      expect(history.current, 10);
    });

    test('replace changes the current step only', () {
      final history = ReviewHistory(0)..push(1);
      history.replace(5);
      expect(history.current, 5);
      history.undo();
      expect(history.current, 0);
    });
  });

  group('ReviewSession', () {
    late Mask left, right;
    late ReviewSession session;

    setUp(() {
      left = rect(w, h, 10, 10, 40, 60);
      right = rect(w, h, 50, 10, 90, 60);
      session = ReviewSession([fig(1, left), fig(2, right, fromSplit: true)]);
    });

    test('figures are kept largest first; taps pick the smallest one', () {
      expect(session.figures.map((f) => f.key), [2, 1]);
      final big = ReviewSession([fig(1, rect(w, h, 0, 0, w, h)), fig(2, left)]);
      expect(big.figureAt(20, 20)!.key, 2);
      expect(big.figureAt(80, 70)!.key, 1);
      expect(session.figureAt(45, 30), isNull);
    });

    test('toggle selects and deselects; selectOnly replaces', () {
      session.toggle(1);
      session.toggle(2);
      expect(session.selected, {1, 2});
      session.toggle(1);
      expect(session.selected, {2});
      expect(session.selectedFigure!.key, 2);
      session.selectOnly(1);
      expect(session.selected, {1});
      session.selectOnly(null);
      expect(session.selected, isEmpty);
      session.toggle(99);
      expect(session.selected, isEmpty);
    });

    test('merge needs two, unites the masks and keeps the largest\'s role', () {
      session = ReviewSession([
        fig(1, left),
        fig(2, right, role: DefaultRole.movable, fromSplit: true),
      ]);
      session.selectOnly(1);
      expect(session.merge(), ReviewMiss.selectTwo);
      session
        ..selectOnly(null)
        ..toggle(1)
        ..toggle(2);
      expect(session.merge(), isNull);
      expect(session.figures, hasLength(1));
      final merged = session.figures.single;
      expect(merged.key, 2);
      expect(merged.defaultRole, DefaultRole.movable);
      expect(merged.fromSplit, isFalse);
      expect(merged.mask.area, left.area + right.area);
      expect(session.selected, {2});
      session.undo();
      expect(session.figures, hasLength(2));
      expect(session.selected, {2});
    });

    test('a cut line splits the figure it crosses; parts keep the role', () {
      final wide = rect(w, h, 10, 10, 90, 60);
      final s = ReviewSession([fig(7, wide, role: DefaultRole.fixed)]);
      expect(s.cut([p(50, 0), p(50, 80)]), isNull);
      expect(s.figures, hasLength(2));
      expect(
          s.figures.every((f) => f.defaultRole == DefaultRole.fixed), isTrue);
      expect(s.figures.map((f) => f.key), contains(7));
      expect(s.selected, hasLength(2));
      expect(s.figures[0].mask.area + s.figures[1].mask.area, wide.area);
      s.undo();
      expect(s.figures.single.mask.samePixels(wide), isTrue);
      expect(s.selected, {7});
      s.redo();
      expect(s.figures, hasLength(2));
    });

    group('seed taps', () {
      test('seeds group per figure; seeds on paper are left out', () {
        final a = rect(w, h, 0, 0, 40, 40), b = rect(w, h, 50, 0, 90, 40);
        final s = ReviewSession([fig(1, a), fig(2, b)]);
        final groups = s.seedsToSeparate(
            [p(10, 10), p(30, 30), p(60, 10), p(95, 70), p(-5, 3)]);
        expect(groups.keys, unorderedEquals([1, 2]));
        expect(groups[1], [p(10, 10), p(30, 30)]);
        expect(groups[2], [p(60, 10)]);
        expect(s.seedsToSeparate([p(10, 10), p(60, 10)], minSeeds: 2), isEmpty);
      });

      test('a seed goes to the figure a tap selects; near misses snap', () {
        final big = rect(w, h, 0, 0, 60, 60),
            small = rect(w, h, 10, 10, 20, 20);
        // The small figure first in the list: the seed still goes to it (the smallest).
        final s = ReviewSession([fig(2, small), fig(1, big)]);
        expect(s.seedsToSeparate([p(15, 15)]).keys, [2]);
        // Just off the big figure's right edge: nothing without a snap radius.
        expect(s.seedsToSeparate([p(63, 30)]), isEmpty);
        final snapped = s.seedsToSeparate([p(63, 30)], snapRadius: 4);
        expect(snapped.keys, [1]);
        expect(snapped[1]!.single.x, lessThan(60));
      });

      test('separate replaces a figure with its parts like a cut', () {
        final whole = rect(w, h, 10, 10, 90, 60);
        final left = rect(w, h, 10, 10, 60, 60),
            right = rect(w, h, 60, 10, 90, 60);
        final s = ReviewSession([
          ReviewFigure(
              key: 7,
              mask: whole,
              defaultRole: DefaultRole.fixed,
              savedId: const FigureId('lib-7')),
          fig(8, rect(w, h, 0, 70, 20, 80)),
        ]);
        // Smaller part first: the largest still keeps the key, role and library id.
        expect(
            s.separate({
              7: [right, left]
            }),
            isNull);
        expect(s.figures, hasLength(3));
        final kept = s.figure(7)!;
        expect(kept.mask.samePixels(left), isTrue);
        expect(kept.savedId, const FigureId('lib-7'));
        final added = s.figures.firstWhere((f) => f.key > 8);
        expect(added.mask.samePixels(right), isTrue);
        expect(added.defaultRole, DefaultRole.fixed);
        expect(added.savedId, isNull);
        expect(s.selected, {7, added.key});
        // One undo step.
        s.undo();
        expect(s.figures, hasLength(2));
        expect(s.figure(7)!.mask.samePixels(whole), isTrue);
      });

      test('nothing to divide is a miss and no step', () {
        final s = ReviewSession([fig(1, rect(w, h, 0, 0, 40, 40))]);
        expect(s.separate({}), ReviewMiss.seedsMissed);
        expect(
            s.separate({
              1: [rect(w, h, 0, 0, 40, 40)]
            }),
            ReviewMiss.seedsMissed);
        expect(
            s.separate({
              9: [rect(w, h, 0, 0, 10, 10), rect(w, h, 20, 0, 30, 10)]
            }),
            ReviewMiss.seedsMissed);
        expect(s.canUndo, isFalse);
      });
    });

    test('a cut line that divides nothing is a miss and no step', () {
      expect(session.cut([p(45, 0), p(45, 80)]), ReviewMiss.cutMissed);
      expect(session.cut([p(20, 0), p(20, 30)]), ReviewMiss.cutMissed);
      expect(session.canUndo, isFalse);
    });

    test('with one figure selected, the cut acts on it only', () {
      session.selectOnly(1);
      // Crosses only the right figure: no cut of the selected left one.
      expect(session.cut([p(70, 0), p(70, 80)]), ReviewMiss.cutMissed);
      expect(session.cut([p(25, 0), p(25, 80)]), isNull);
      expect(session.figures, hasLength(3));
    });

    test('brush adds and erases on the selected figure', () {
      expect(session.brush([p(45, 30)], 3, add: true), ReviewMiss.selectOne);
      session.selectOnly(1);
      expect(session.brush([p(40, 30), p(46, 30)], 3, add: true), isNull);
      final grown = session.figure(1)!.mask;
      expect(grown.area, greaterThan(left.area));
      expect(grown.isSet(44, 30), isTrue);
      expect(session.brush([p(20, 10), p(20, 60)], 2, add: false), isNull);
      expect(session.figure(1)!.mask.isSet(20, 30), isFalse);
      // Painting inside the figure changes nothing.
      expect(session.brush([p(30, 30)], 2, add: true), ReviewMiss.noChange);
      session
        ..undo()
        ..undo();
      expect(session.figure(1)!.mask.samePixels(left), isTrue);
    });

    test('erasing a figure away deletes it', () {
      session.selectOnly(1);
      expect(session.brush([p(25, 35)], 60, add: false), isNull);
      expect(session.figure(1), isNull);
      expect(session.selected, isEmpty);
      session.undo();
      expect(session.figure(1), isNotNull);
    });

    group('removed parts become figures', () {
      // The image is 100 × 80, so a part is kept from 16 pixels on (0.2 %).
      test('erasing across a thin neck keeps the erased neck as a figure', () {
        // Two blocks joined by a neck 4 px high and 10 px long.
        final dumbbell = rect(w, h, 10, 10, 30, 40)
            .union(rect(w, h, 30, 23, 40, 27))
            .union(rect(w, h, 40, 10, 60, 40));
        final s = ReviewSession([fig(1, dumbbell)]);
        s.selectOnly(1);
        expect(s.brush([p(35, 15), p(35, 35)], 3, add: false), isNull);
        expect(s.keptParts, 1);
        expect(s.figures, hasLength(2));
        final edited = s.figure(1)!;
        expect(edited.mask.isSet(35, 25), isFalse);
        expect(edited.mask.isSet(20, 25) && edited.mask.isSet(50, 25), isTrue);
        final part = s.figures.singleWhere((f) => f.key != 1);
        expect(part.defaultRole, DefaultRole.movable,
            reason: 'pre-sorted like a new figure: a small part');
        expect(part.mask.isSet(35, 25), isTrue);
        expect(part.mask.area + edited.mask.area, dumbbell.area);
        expect(part.mask.overlap(edited.mask), 0);
        // The edited figure stays selected.
        expect(s.selected, {1});
      });

      test('a speck-sized erase keeps nothing', () {
        session.selectOnly(1);
        // A 3 × 3 disc at the corner: under 16 pixels inside the figure.
        expect(session.brush([p(10, 10)], 2, add: false), isNull);
        expect(session.keptParts, 0);
        expect(session.figures, hasLength(2));
        expect(session.figure(1)!.mask.isSet(10, 10), isFalse);
      });

      test('lasso − keeps its area as a figure; one undo restores all', () {
        session.selectOnly(2);
        final before = session.figures;
        expect(
            session.lasso([p(50, 10), p(60, 10), p(60, 20), p(50, 20)],
                add: false),
            isNull);
        expect(session.keptParts, 1);
        expect(session.figures, hasLength(3));
        final part =
            session.figures.singleWhere((f) => f.key != 1 && f.key != 2).mask;
        expect(part.area, 100);
        expect(part.isSet(55, 15), isTrue);
        expect(session.figure(2)!.mask.isSet(55, 15), isFalse);
        session.undo();
        expect(session.keptParts, 0);
        expect(session.figures, hasLength(2));
        expect(session.figure(2)!.mask.samePixels(right), isTrue);
        expect(session.figures.map((f) => f.key), before.map((f) => f.key));
        session.redo();
        expect(session.figures, hasLength(3));
      });

      test('a stroke that leaves and re-enters the figure keeps two parts', () {
        session.selectOnly(2);
        // Into the figure's top edge, out, around it and in along its bottom edge.
        expect(
            session.brush(
                [p(70, 10), p(70, 2), p(95, 2), p(95, 60), p(70, 60)], 3,
                add: false),
            isNull);
        expect(session.keptParts, 2);
        expect(session.figures, hasLength(4));
      });

      test('erasing a figure away keeps nothing', () {
        session.selectOnly(1);
        expect(session.brush([p(25, 35)], 60, add: false), isNull);
        expect(session.keptParts, 0);
        expect(session.figures.map((f) => f.key), [2]);
      });

      test('painting, refining and other edits keep no parts', () {
        session.selectOnly(1);
        session.lasso([p(50, 10), p(60, 10), p(60, 20), p(50, 20)], add: false);
        expect(session.keptParts, 0); // nothing of figure 1 inside
        expect(session.brush([p(40, 30), p(46, 30)], 3, add: true), isNull);
        expect(session.keptParts, 0);
        expect(session.replaceMask(1, rect(w, h, 12, 12, 38, 58)), isNull);
        expect(session.keptParts, 0);
        expect(session.figures, hasLength(2));
      });
    });

    test(
        'recut lists the saved figures whose mask changed since the load or '
        'the last save (plan ask-the-ai-again)', () {
      final s = ReviewSession([
        ReviewFigure(
            key: 1,
            mask: rect(w, h, 10, 10, 40, 60),
            defaultRole: DefaultRole.actor,
            savedId: const FigureId('fox')),
        ReviewFigure(
            key: 2,
            mask: rect(w, h, 50, 10, 90, 60),
            defaultRole: DefaultRole.actor,
            savedId: const FigureId('cat')),
        fig(3, rect(w, h, 0, 70, 20, 80)),
      ]);
      expect(s.recut, isEmpty);
      s.setName(2, 'Minka');
      expect(s.recut, isEmpty, reason: 'a name is no new cut');
      expect(s.replaceMask(1, rect(w, h, 12, 10, 40, 62)), isNull);
      expect(s.replaceMask(3, rect(w, h, 0, 68, 22, 80)), isNull);
      expect(s.recut, {const FigureId('fox')}, reason: 'new figures not');
      s.undo();
      s.undo();
      expect(s.recut, isEmpty, reason: 'undone back to the loaded cut');
      s.redo();
      s.markSaved();
      expect(s.recut, isEmpty);
    });

    group('isDirty', () {
      test('dirty after an edit, clean after undo back to the start', () {
        expect(session.isDirty, isFalse);
        session.selectOnly(1);
        expect(session.isDirty, isFalse); // the selection is no edit
        session.setOrientation(1, FigureOrientation.sideLeft);
        expect(session.isDirty, isTrue);
        session.undo();
        expect(session.isDirty, isFalse);
        session.redo();
        expect(session.isDirty, isTrue);
      });

      test('clean after markSaved; dirty again after an edit or undo', () {
        session.selectOnly(1);
        session.setOrientation(1, FigureOrientation.sideLeft);
        session.markSaved();
        expect(session.isDirty, isFalse);
        session.undo();
        expect(session.isDirty, isTrue);
        session.redo();
        expect(session.isDirty, isFalse);
        session.setName(1, 'Mimi');
        expect(session.isDirty, isTrue);
      });

      test('choosing the orientation it already has is no step', () {
        session.setOrientation(1, FigureOrientation.sideRight);
        session.setName(1, '');
        expect(session.isDirty, isFalse);
        expect(session.canUndo, isFalse);
      });

      test('typing on after a save is dirty', () {
        session.setName(1, 'Mi');
        session.markSaved();
        session.setName(1, 'Mimi'); // folded into the saved step
        expect(session.isDirty, isTrue);
      });
    });

    test('lasso adds, subtracts and makes new figures', () {
      session.selectOnly(2);
      expect(
          session
              .lasso([p(50, 60), p(90, 60), p(90, 75), p(50, 75)], add: true),
          isNull);
      expect(session.figure(2)!.mask.isSet(70, 70), isTrue);
      expect(session.figure(2)!.fromSplit, isFalse);
      expect(
          session
              .lasso([p(50, 10), p(90, 10), p(90, 20), p(50, 20)], add: false),
          isNull);
      expect(session.figure(2)!.mask.isSet(70, 15), isFalse);
      session.selectOnly(null);
      expect(
          session.lassoNew([p(0, 70), p(10, 70), p(10, 80), p(0, 80)],
              width: w, height: h),
          isNull);
      final added = session.selectedFigure!;
      expect(added.defaultRole, DefaultRole.movable,
          reason: 'pre-sorted: a small new figure');
      expect(added.mask.area, 100);
      expect(session.lassoNew([p(0, 0), p(1, 1)], width: w, height: h),
          ReviewMiss.noChange);
    });

    test('delete removes the selected figures', () {
      expect(session.delete(), ReviewMiss.selectOne);
      session
        ..toggle(1)
        ..toggle(2);
      expect(session.delete(), isNull);
      expect(session.figures, isEmpty);
      session.undo();
      expect(session.figures, hasLength(2));
    });

    test('replaceMask (refine edge) is one step; empty masks are refused', () {
      expect(session.replaceMask(1, rect(w, h, 12, 12, 38, 58)), isNull);
      expect(session.figure(1)!.mask.area, 26 * 46);
      expect(session.replaceMask(1, Mask.empty(w, h)), ReviewMiss.noChange);
      expect(session.replaceMask(99, left), ReviewMiss.selectOne);
      session.undo();
      expect(session.figure(1)!.mask.samePixels(left), isTrue);
    });

    test('the orientation is undoable; the default role stays as pre-sorted',
        () {
      final s = ReviewSession([ReviewFigure.suggested(1, left)]);
      final role = s.figure(1)!.defaultRole;
      s.setOrientation(1, FigureOrientation.sideLeft);
      expect(s.figure(1)!.defaultRole, role);
      expect(s.figure(1)!.orientation, FigureOrientation.sideLeft);
      s.undo();
      expect(s.figure(1)!.orientation, FigureOrientation.sideRight);
    });

    test(
        'a new figure\'s orientation is guessed from its role until the '
        'family picks one, the guessed one included (U9)', () {
      expect(ReviewFigure.guessOrientation(DefaultRole.fixed),
          FigureOrientation.none);
      expect(ReviewFigure.guessOrientation(DefaultRole.movable),
          FigureOrientation.sideRight);
      expect(ReviewFigure.guessOrientation(DefaultRole.actor),
          FigureOrientation.sideRight);
      final s = ReviewSession([ReviewFigure.suggested(1, left)]);
      final guess = s.figure(1)!;
      expect(guess.orientationGuessed, isTrue);
      expect(
          guess.orientation, ReviewFigure.guessOrientation(guess.defaultRole));
      // Confirming the guess is a choice: one undo step, no longer a guess.
      s.setOrientation(1, guess.orientation);
      expect(s.figure(1)!.orientationGuessed, isFalse);
      expect(s.canUndo, isTrue);
      s.setOrientation(1, guess.orientation);
      s.undo();
      expect(s.figure(1)!.orientationGuessed, isTrue);
      // A figure from the library was chosen before.
      expect(fig(2, left).orientationGuessed, isFalse);
    });

    test('typing a name is one undo step per figure', () {
      session.setName(1, 'C');
      session.setName(1, 'Ca');
      session.setName(1, 'Cat');
      session.setName(2, 'Tree');
      expect(session.figure(1)!.name, 'Cat');
      session.undo();
      expect(session.figure(2)!.name, '');
      expect(session.figure(1)!.name, 'Cat');
      session.undo();
      expect(session.figure(1)!.name, '');
      expect(session.canUndo, isFalse);
    });

    test('replaceAll is one step and keeps keys unique', () {
      session.replaceAll([fig(1, right)]);
      expect(session.figures.single.mask.samePixels(right), isTrue);
      final key = session.takeKey();
      expect(key, greaterThan(2));
      session.undo();
      expect(session.figures, hasLength(2));
    });

    test('at least 30 steps can be undone', () {
      session.selectOnly(1);
      for (var i = 0; i < 35; i++) {
        session.brush([p(41.5 + i, 70.5)], 0.6, add: true);
      }
      var undos = 0;
      while (session.canUndo) {
        session.undo();
        undos++;
      }
      expect(undos, greaterThanOrEqualTo(30));
    });
  });

  group('cut more', () {
    test('copyIn adds a new, unlinked figure with the reference\'s mask', () {
      final reference = ReviewFigure(
        key: 0,
        savedId: const FigureId('fox'),
        mask: rect(w, h, 10, 10, 40, 60),
        defaultRole: DefaultRole.movable,
        makesSounds: true,
        name: 'Fox',
        orientation: FigureOrientation.top(90),
      );
      final session = ReviewSession([fig(5, rect(w, h, 60, 10, 90, 60))]);
      expect(session.copyIn(reference), isNull);
      final copy = session.figures.last;
      expect(copy.key, isNot(5));
      expect(copy.savedId, isNull);
      expect(copy.mask.samePixels(reference.mask), isTrue);
      expect((copy.defaultRole, copy.makesSounds), (DefaultRole.movable, true));
      expect(copy.name, 'Fox');
      expect(copy.orientation, FigureOrientation.top(90));
      expect(session.selected, {copy.key});
      expect(session.isDirty, isTrue);
      // The copy merges with other parts; the reference stays as it was.
      session.toggle(5);
      expect(session.merge(), isNull);
      expect(session.figures, hasLength(1));
      expect(reference.mask.area, 30 * 50);
      expect(reference.savedId, const FigureId('fox'));
      session.undo();
      session.undo();
      expect(session.figures, hasLength(1));
      expect(session.figures.single.key, 5);
      expect(session.copyIn(fig(9, Mask.empty(w, h))), ReviewMiss.noChange);
    });

    test('withoutExisting drops fresh figures matching an existing one', () {
      final existing = [fig(0, rect(w, h, 10, 10, 40, 60))];
      final fresh = [
        fig(10, rect(w, h, 11, 11, 40, 60)), // IoU ≈ 0.95
        fig(11, rect(w, h, 10, 10, 40, 35)), // IoU 0.5: a part, kept
        fig(12, rect(w, h, 60, 10, 90, 60)),
      ];
      expect(
          [for (final f in withoutExisting(fresh, existing)) f.key], [11, 12]);
      expect(withoutExisting(fresh, const []), hasLength(3));
    });
  });

  group('carryOver', () {
    test(
        'fresh figures take the id, default role and name of the figure they match',
        () {
      final saved = ReviewFigure(
        key: 1,
        savedId: const FigureId('f1'),
        mask: rect(w, h, 10, 10, 40, 60),
        defaultRole: DefaultRole.movable,
        makesSounds: true,
        name: 'Ball',
        orientation: FigureOrientation.top(45),
      );
      final other = ReviewFigure(
          key: 2,
          mask: rect(w, h, 60, 10, 90, 60),
          defaultRole: DefaultRole.fixed);
      final fresh = [
        ReviewFigure.suggested(10, rect(w, h, 11, 11, 41, 61), fromSplit: true),
        ReviewFigure.suggested(11, rect(w, h, 60, 60, 70, 70)),
      ];
      final result = carryOver(fresh, [saved, other]);
      expect(result[0].key, 10);
      expect(result[0].savedId, const FigureId('f1'));
      expect(result[0].defaultRole, DefaultRole.movable);
      expect(result[0].makesSounds, isTrue);
      expect(result[0].name, 'Ball');
      expect(result[0].orientation, FigureOrientation.top(45));
      expect(result[0].fromSplit, isTrue);
      expect(result[0].mask.samePixels(fresh[0].mask), isTrue);
      expect(result[1], same(fresh[1]));
    });

    test('each previous figure is used once, best overlap first', () {
      final old = ReviewFigure(
          key: 1,
          savedId: const FigureId('f1'),
          mask: rect(w, h, 10, 10, 50, 50),
          defaultRole: DefaultRole.movable);
      final fresh = [
        ReviewFigure.suggested(10, rect(w, h, 10, 10, 45, 50)),
        ReviewFigure.suggested(11, rect(w, h, 10, 10, 50, 50)),
      ];
      final result = carryOver(fresh, [old]);
      expect(result[0].savedId, isNull);
      expect(result[1].savedId, const FigureId('f1'));
    });
  });

  group('conversions', () {
    test('figures from candidates are scaled, pre-sorted and marked split', () {
      final candidates = [
        Candidate(
            box: PixelBox(x: 20, y: 20, width: 60, height: 80),
            mask: rect(60, 80, 0, 0, 60, 80),
            fromSplit: true),
        // Ground across the sheet.
        Candidate(
            box: PixelBox(x: 0, y: 120, width: 200, height: 40),
            mask: rect(200, 40, 0, 0, 200, 40)),
      ];
      final figures = figuresFromCandidates(candidates,
          drawingWidth: 200, drawingHeight: 160, width: 100, height: 80);
      expect(figures, hasLength(2));
      expect(figures[0].mask.bounds,
          PixelBox(x: 10, y: 10, width: 30, height: 40));
      expect(figures[0].fromSplit, isTrue);
      expect(figures[0].defaultRole, DefaultRole.actor);
      expect(figures[1].defaultRole, DefaultRole.fixed);
      expect(figures.map((f) => f.key), [0, 1]);
    });

    test('a saved figure keeps its id, default role and makes sounds', () {
      final saved = Figure(
        id: const FigureId('f1'),
        drawing: const DrawingId('d1'),
        defaultRole: DefaultRole.movable,
        makesSounds: true,
        name: 'Ball',
        orientation: FigureOrientation.top(45),
        box: PixelBox(x: 40, y: 40, width: 20, height: 20),
        createdAt: DateTime(2026),
      );
      final figure = reviewFigureFromSaved(5, saved, rect(20, 20, 0, 0, 20, 20),
          drawingWidth: 200, drawingHeight: 160, width: 100, height: 80);
      expect(figure.savedId, const FigureId('f1'));
      expect((figure.defaultRole, figure.makesSounds),
          (DefaultRole.movable, true));
      expect(figure.name, 'Ball');
      expect(figure.orientation, FigureOrientation.top(45));
      expect(figure.mask.bounds, PixelBox(x: 20, y: 20, width: 10, height: 10));
    });
  });

  group('the AI scan in the review (plan ai-scan)', () {
    // Two new figures in a 100 × 80 working image: a person (left) and a ball (right).
    ReviewFigure person() =>
        ReviewFigure.suggested(0, rect(w, h, 10, 10, 40, 70));
    ReviewFigure ball() =>
        ReviewFigure.suggested(1, rect(w, h, 70, 60, 80, 70));
    final personFinding = FigureFinding(
      box: NormRect(0.1, 0.125, 0.4, 0.875),
      name: 'Oma',
      role: DefaultRole.actor,
      makesSounds: true,
      orientation: FigureOrientation.sideLeft,
    );
    final ballFinding = FigureFinding(
        box: NormRect(0.69, 0.74, 0.81, 0.88), name: 'Ball', what: 'Ball');

    test('matches new figures to the open findings and shows the AI\'s values',
        () {
      final figures = withFindings([
        person(),
        ball()
      ], [
        ballFinding,
        personFinding,
        FigureFinding(name: 'no box')
      ], [
        0,
        1,
        2
      ], width: w, height: h);
      final oma = figures.firstWhere((f) => f.key == 0);
      expect((oma.name, oma.defaultRole, oma.makesSounds, oma.orientation),
          ('Oma', DefaultRole.actor, true, FigureOrientation.sideLeft));
      expect(oma.orientationGuessed, isFalse);
      expect(oma.ai!.finding, 1);
      expect(oma.ai!.fields, {
        FigureField.name,
        FigureField.defaultRole,
        FigureField.makesSounds,
        FigureField.orientation,
      });
      expect(oma.ai!.before.name, '');
      expect(oma.ai!.before.orientation, FigureOrientation.sideRight);
      final ball1 = figures.firstWhere((f) => f.key == 1);
      expect(ball1.name, 'Ball');
      expect(ball1.ai!.fields, {FigureField.name});
      expect(ball1.defaultRole, ball().defaultRole);
      expect(ball1.orientationGuessed, isTrue,
          reason: 'the AI gave no orientation');
    });

    test('only open findings and only new, unmatched figures take part', () {
      final saved = ReviewFigure(
          key: 2,
          savedId: const FigureId('kept'),
          mask: rect(w, h, 10, 10, 40, 70),
          defaultRole: DefaultRole.movable);
      final figures = withFindings(
          [saved, ball()], [personFinding, ballFinding], [1],
          width: w, height: h);
      expect(figures.firstWhere((f) => f.key == 2).ai, isNull);
      expect(figures.firstWhere((f) => f.key == 1).ai!.finding, 1);
      final again = withFindings(figures, [personFinding, ballFinding], [0, 1],
          width: w, height: h);
      expect(again.firstWhere((f) => f.key == 1).ai!.finding, 1,
          reason: 'already matched');
      expect(
          withFindings([ball()], [ballFinding], const [], width: w, height: h)
              .single
              .ai,
          isNull);
    });

    test(
        'a field the family changes is no longer the AI\'s; the session '
        'keeps the match through edits and undo', () {
      final session = ReviewSession(withFindings(
          [person(), ball()], [personFinding], [0],
          width: w, height: h));
      session.setName(0, 'Granny');
      expect(session.figure(0)!.fromAi(FigureField.name), isFalse);
      expect(session.figure(0)!.fromAi(FigureField.defaultRole), isTrue);
      session.setOrientation(0, FigureOrientation.front);
      expect(session.figure(0)!.fromAi(FigureField.orientation), isFalse);
      session.undo();
      session.undo();
      expect(session.figure(0)!.fromAi(FigureField.name), isTrue);
      // A merge keeps the largest figure's match.
      session
        ..toggle(0)
        ..toggle(1);
      expect(session.merge(), isNull);
      expect(session.figure(0)!.ai!.finding, 0);
    });

    test('the AI\'s fields the family changes or clears become theirs', () {
      final session = ReviewSession(withFindings(
          [person(), ball()], [personFinding], [0],
          width: w, height: h));
      session.setName(0, '');
      expect(session.figure(0)!.ai!.byFamily, {FigureField.name});
      session.setOrientation(0, FigureOrientation.front);
      expect(session.figure(0)!.ai!.byFamily,
          {FigureField.name, FigureField.orientation});
      // A field the AI didn't set never counts.
      expect(session.figure(0)!.ai!.without({FigureField.name}).byFamily,
          {FigureField.name, FigureField.orientation});
    });

    test('a finding a figure shows isn\'t offered to another', () {
      final first =
          withFindings([person()], [personFinding], [0], width: w, height: h);
      final again = withFindings([
        ...first,
        ReviewFigure.suggested(7, rect(w, h, 10, 10, 40, 70))
      ], [
        personFinding
      ], [
        0
      ], width: w, height: h);
      expect(again.firstWhere((f) => f.key == 7).ai, isNull);
    });

    test('finding figures again keeps the AI\'s values of the same figure', () {
      final previous =
          withFindings([person()], [personFinding], [0], width: w, height: h);
      final fresh = [ReviewFigure.suggested(5, rect(w, h, 10, 10, 40, 70))];
      final carried = carryOver(fresh, previous).single;
      expect(carried.name, 'Oma');
      expect(carried.ai!.finding, 0);
    });
  });

  test(
      '"found by the AI" stays through the family\'s edits and merges, and '
      'parts erased away are their own', () {
    final finding = FigureFinding(
        box: NormRect(0, 0, 0.5, 1), name: 'Anna', role: DefaultRole.actor);
    final found = ReviewFigure.suggested(0, rect(10, 10, 0, 0, 5, 10))
        .withFinding(0, finding, foundByAi: true);
    final other = ReviewFigure.suggested(1, rect(10, 10, 6, 0, 8, 4));
    expect(found.foundByAi, isTrue);
    expect(found.name, 'Anna');
    final session = ReviewSession([found, other]);
    session.setName(0, 'Anni');
    expect(session.figure(0)!.foundByAi, isTrue);
    session.selectOnly(0);
    session.brush([p(4.5, 5)], 1, add: false);
    expect(session.figure(0)!.foundByAi, isTrue);
    expect(session.figures.where((f) => f.key > 1).every((f) => !f.foundByAi),
        isTrue);
    session
      ..selectOnly(0)
      ..toggle(1);
    expect(session.merge(), isNull);
    expect(session.figure(0)!.foundByAi, isTrue,
        reason: 'the largest keeps its marks');
    expect(other.withFinding(0, finding).foundByAi, isFalse,
        reason: 'a matched local figure is not the AI\'s cut');
  });
}
