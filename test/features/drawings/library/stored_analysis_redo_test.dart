// SPDX-License-Identifier: AGPL-3.0-or-later

// Undo and redo of the AI's values take turns (plan ai-review-fixes, Decision 4): the pure rules
// of the scan and parts records.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/library/domain/ids.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:kritzel_theater/features/drawings/library/domain/stored_analysis.dart';

void main() {
  const id = FigureId('f1');

  Figure figure({String? name, Set<FigureField> familyEdited = const {}}) =>
      Figure(
        id: id,
        drawing: const DrawingId('d1'),
        defaultRole: DefaultRole.actor,
        name: name,
        box: PixelBox(x: 0, y: 0, width: 10, height: 10),
        createdAt: DateTime.utc(2026, 12, 18),
        familyEdited: familyEdited,
      );

  group('a figure field', () {
    final applied = AppliedFigure(
        figure: id,
        finding: 0,
        fields: {FigureField.name: const Change('Mia', 'Mira')});

    test('holding the AI\'s value: undo, no redo', () {
      final current = figure(name: 'Mira');
      expect(applied.canUndo(current, FigureField.name), isTrue);
      expect(applied.canRedo(current, FigureField.name), isFalse);
    });

    test('after the undo (the value before, the family\'s): redo to the AI\'s',
        () {
      final current = figure(name: 'Mia', familyEdited: {FigureField.name});
      expect(applied.canUndo(current, FigureField.name), isFalse);
      expect(applied.canRedo(current, FigureField.name), isTrue);
      expect(applied.redone(FigureField.name), 'Mira');
    });

    test(
        'after the redo (the AI\'s value, the family\'s): undo again only as '
        'a redo', () {
      final current = figure(name: 'Mira', familyEdited: {FigureField.name});
      expect(applied.canUndo(current, FigureField.name), isFalse,
          reason: 'a hand edit to the AI\'s value');
      expect(
          applied.canUndo(current, FigureField.name, afterRedo: true), isTrue);
      expect(applied.canRedo(current, FigureField.name), isFalse);
    });

    test('a hand edit to another value ends both', () {
      final current = figure(name: 'Lena', familyEdited: {FigureField.name});
      expect(
          applied.canUndo(current, FigureField.name, afterRedo: true), isFalse);
      expect(applied.canRedo(current, FigureField.name), isFalse);
    });

    test('equal values or a field the AI didn\'t set: neither', () {
      final same = AppliedFigure(
          figure: id,
          finding: 0,
          fields: {FigureField.name: const Change('Mia', 'Mia')});
      final current = figure(name: 'Mia');
      expect(same.canRedo(current, FigureField.name), isFalse);
      expect(same.canUndo(current, FigureField.name), isFalse);
      expect(applied.canRedo(current, FigureField.orientation), isFalse);
      expect(applied.redone(FigureField.orientation), isNull);
    });
  });

  group('a description field', () {
    final before = FigureDescription(what: 'cat', source: DescriptionSource.ai);
    final after =
        FigureDescription(what: 'tiger', source: DescriptionSource.ai);
    final applied = AppliedFigure(
        figure: id, finding: 0, description: Change(before, after));
    const what = FigureDescriptionField.what;

    test('undo, then redo, then undo again', () {
      expect(applied.canUndoDescription(after, what), isTrue);
      expect(applied.canRedoDescription(after, what), isFalse);
      final undone = applied
          .undoneDescription(after, what)
          .copyWith(editedByFamily: {what});
      expect(undone.what, 'cat');
      expect(applied.canUndoDescription(undone, what), isFalse);
      expect(applied.canRedoDescription(undone, what), isTrue);
      final redone = applied
          .redoneDescription(undone, what)
          .copyWith(editedByFamily: {what});
      expect(redone.what, 'tiger');
      expect(applied.canRedoDescription(redone, what), isFalse);
      expect(applied.canUndoDescription(redone, what), isFalse);
      expect(applied.canUndoDescription(redone, what, afterRedo: true), isTrue);
    });

    test('a hand edit to another value ends both; no description: neither', () {
      final edited = FigureDescription(
          what: 'lion',
          source: DescriptionSource.family,
          editedByFamily: {what});
      expect(applied.canRedoDescription(edited, what), isFalse);
      expect(
          applied.canUndoDescription(edited, what, afterRedo: true), isFalse);
      expect(applied.canRedoDescription(null, what), isFalse);
    });

    test('nothing before the AI: the redo fills the empty field', () {
      final fromNothing = AppliedFigure(
          figure: id, finding: 0, description: Change(null, after));
      final empty = FigureDescription(source: DescriptionSource.family);
      expect(fromNothing.canRedoDescription(empty, what), isTrue);
      expect(fromNothing.redoneDescription(empty, what).what, 'tiger');
    });
  });

  group('a drawing field', () {
    final before =
        DrawingDescription(title: 'Room', source: DescriptionSource.family);
    final after =
        DrawingDescription(title: 'In the room', source: DescriptionSource.ai);
    final applied = AppliedAnalysis(drawing: Change(before, after));
    const title = DrawingDescriptionField.title;

    test('undo, then redo, then undo again; equal values: neither', () {
      expect(applied.canRedoDrawing(after, title), isFalse);
      final undone = applied.undoneDrawing(after, title);
      expect(applied.canRedoDrawing(undone, title), isTrue);
      final redone = applied
          .redoneDrawing(undone, title)
          .copyWith(editedByFamily: {title});
      expect(redone.title, 'In the room');
      expect(applied.canUndoDrawing(redone, title), isFalse);
      expect(applied.canUndoDrawing(redone, title, afterRedo: true), isTrue);
      final same = AppliedAnalysis(drawing: Change(after, after));
      expect(same.canRedoDrawing(after, title), isFalse);
    });
  });

  group('the parts', () {
    PartFinding part(String label) => PartFinding(label: label);
    FigureParts answer(List<PartFinding> parts) => FigureParts(
        formatVersion: 1, model: 'test/model', language: 'en', parts: parts);
    final record = StoredParts(
        result: answer([part('tail'), part('ear')]),
        analysedAt: DateTime.utc(2026, 12, 18),
        before: [part('head')]);
    final ai = FigureDescription(
        parts: [part('tail'), part('ear')], source: DescriptionSource.ai);

    test('undo, then redo, then undo again', () {
      expect(record.canUndo(ai), isTrue);
      expect(record.canRedo(ai), isFalse);
      final undone = record
          .undone(ai)
          .copyWith(editedByFamily: {FigureDescriptionField.parts});
      expect([for (final p in undone.parts) p.label], ['head']);
      expect(record.canUndo(undone), isFalse);
      expect(record.canRedo(undone), isTrue);
      final redone = record
          .redone(undone)
          .copyWith(editedByFamily: {FigureDescriptionField.parts});
      expect([for (final p in redone.parts) p.label], ['tail', 'ear']);
      expect(record.canRedo(redone), isFalse);
      expect(record.canUndo(redone), isFalse);
      expect(record.canUndo(redone, afterRedo: true), isTrue);
    });

    test('a removed part ends both; an answer equal to before: neither', () {
      final edited = FigureDescription(
          parts: [part('tail')],
          source: DescriptionSource.family,
          editedByFamily: {FigureDescriptionField.parts});
      expect(record.canRedo(edited), isFalse);
      expect(record.canUndo(edited, afterRedo: true), isFalse);
      final same = StoredParts(
          result: answer([part('head')]),
          analysedAt: DateTime.utc(2026, 12, 18),
          before: [part('head')]);
      final current = FigureDescription(
          parts: [part('head')], source: DescriptionSource.ai);
      expect(same.canRedo(current), isFalse);
      expect(same.canUndo(current), isFalse);
    });
  });
}
