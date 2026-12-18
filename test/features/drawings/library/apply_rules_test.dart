// SPDX-License-Identifier: AGPL-3.0-or-later

// Whose value wins (ADR-0017 amendment 1 item 3) as pure rules, without a database (review A2):
// the store's tests (analysis_library_test.dart) cover the same rules through the library.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/domain/apply_rules.dart';
import 'package:kritzel_theater/features/drawings/library/domain/background_plates.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure_orientation.dart';
import 'package:kritzel_theater/features/drawings/library/domain/ids.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:kritzel_theater/features/drawings/library/domain/stored_analysis.dart';

Figure _figure(
        {String? name,
        DefaultRole role = DefaultRole.actor,
        Set<FigureField> edited = const {},
        PlateRecipe? plate,
        String id = 'f1'}) =>
    Figure(
      id: FigureId(id),
      drawing: const DrawingId('d1'),
      defaultRole: role,
      name: name,
      box: PixelBox(x: 0, y: 0, width: 10, height: 10),
      createdAt: DateTime.utc(2026, 12, 17),
      plate: plate,
      familyEdited: edited,
    );

FigureFinding _finding(
        {String? name = 'Drache',
        DefaultRole? role = DefaultRole.movable,
        bool? makesSounds,
        FigureOrientation? orientation,
        String? what,
        String? summary}) =>
    FigureFinding(
        name: name,
        role: role,
        makesSounds: makesSounds,
        orientation: orientation,
        what: what,
        summary: summary);

DrawingAnalysis _analysis(List<FigureFinding> figures,
        {DrawingFindings? drawing}) =>
    DrawingAnalysis(
        formatVersion: 2,
        model: 'test/model',
        language: 'de',
        drawing: drawing ?? DrawingFindings(),
        figures: figures);

void main() {
  group('applyFinding', () {
    test('sets the fields the family didn\'t set and records before and after',
        () {
      final figure = _figure();
      final result =
          applyFinding(figure, null, _finding(what: 'ein Drache'), 2, null);
      expect(result.figure?.name, 'Drache');
      expect(result.figure?.defaultRole, DefaultRole.movable);
      expect(result.applied.finding, 2);
      expect(result.applied.fields[FigureField.name],
          const Change<Object?>(null, 'Drache'));
      expect(result.applied.fields[FigureField.defaultRole],
          const Change<Object?>(DefaultRole.actor, DefaultRole.movable));
      expect(result.description?.what, 'ein Drache');
      expect(result.applied.description?.before, isNull);
    });

    test('keeps every field the family set', () {
      final figure = _figure(
          name: 'Bello',
          role: DefaultRole.fixed,
          edited: {FigureField.name, FigureField.defaultRole});
      final result = applyFinding(figure, null, _finding(), 0, null);
      expect(result.figure, isNull, reason: 'nothing to store');
      expect(result.applied.fields, isEmpty);
    });

    test('replaces a name the previous analysis set, which stays the AI\'s',
        () {
      final previous = AppliedFigure(
          figure: const FigureId('f1'),
          finding: 0,
          fields: {FigureField.name: const Change<Object?>('Bello', 'Drache')});
      final again = _finding(name: 'Lindwurm', role: null);
      // Marked as the family's but still the previous analysis's name.
      final marked = applyFinding(
          _figure(name: 'Drache', edited: {FigureField.name}),
          null,
          again,
          0,
          previous);
      expect(marked.figure?.name, 'Lindwurm');
      expect(marked.figure?.familyEdited, isNot(contains(FigureField.name)));
      // Still the AI's: the "before" stays the value from before the AI first changed it.
      final unmarked =
          applyFinding(_figure(name: 'Drache'), null, again, 0, previous);
      expect(unmarked.applied.fields[FigureField.name],
          const Change<Object?>('Bello', 'Lindwurm'));
    });

    test('changes only the name of a background plate', () {
      final plate =
          _figure(role: DefaultRole.fixed, plate: const AllCutOutsRemoved());
      final result = applyFinding(plate, null,
          _finding(role: DefaultRole.actor, makesSounds: true), 0, null);
      expect(result.figure?.name, 'Drache');
      expect(result.figure?.defaultRole, DefaultRole.fixed);
      expect(result.figure?.makesSounds, plate.makesSounds);
    });

    test('keeps the family\'s description fields and leaves an unreadable one',
        () {
      final family = FigureDescription(
          what: 'ein Hund',
          source: DescriptionSource.family,
          editedByFamily: {FigureDescriptionField.what});
      final finding = _finding(what: 'ein Drache', summary: 'Er fliegt.');
      final merged = applyFinding(_figure(), family, finding, 0, null);
      expect(merged.description?.what, 'ein Hund');
      expect(merged.description?.summary, 'Er fliegt.');
      expect(merged.applied.description?.before, family);

      final unreadable = applyFinding(_figure(), family, finding, 0, null,
          descriptionReadable: false);
      expect(unreadable.description, isNull, reason: 'nothing to store');
      expect(unreadable.applied.description, isNull);
    });
  });

  group('applyDrawingFindings', () {
    test('fills the drawing\'s description and records the change', () {
      final result =
          applyDrawingFindings(null, DrawingFindings(title: 'Im Garten'), null);
      expect(result.after?.title, 'Im Garten');
      expect(result.change, Change<DrawingDescription?>(null, result.after));
    });

    test('changes nothing without findings or with an unreadable description',
        () {
      final stored = DrawingDescription(
          title: 'Unser Garten', source: DescriptionSource.family);
      expect(applyDrawingFindings(stored, DrawingFindings(), null),
          (after: stored, change: null));
      expect(
          applyDrawingFindings(
              stored, DrawingFindings(title: 'Im Garten'), null,
              descriptionReadable: false),
          (after: stored, change: null));
    });
  });

  test('reopenDeletedFindings opens the findings of deleted figures again', () {
    final stored = StoredAnalysis(
      analysis: _analysis([_finding(), _finding(), _finding()]),
      analysedAt: DateTime.utc(2026, 12, 17),
      applied: AppliedAnalysis(figures: [
        AppliedFigure(figure: const FigureId('a'), finding: 0),
        AppliedFigure(figure: const FigureId('b'), finding: 2),
      ], unmatched: [
        1
      ]),
    );
    expect(
        reopenDeletedFindings(
            stored, {const FigureId('a'), const FigureId('b')}),
        same(stored));
    final reopened = reopenDeletedFindings(stored, {const FigureId('a')});
    expect([for (final f in reopened.applied.figures) f.figure],
        [const FigureId('a')]);
    expect(reopened.applied.unmatched, [1, 2]);
  });

  test(
      'rejectFinding closes the finding of a figure put back into the '
      'background; reopenDeletedFindings and the cut assist leave it closed '
      '(plan exploration-fixes)', () {
    final stored = StoredAnalysis(
      analysis: _analysis([
        for (var i = 0; i < 3; i++)
          FigureFinding(
              box: NormRect(i * 0.3, 0.1, i * 0.3 + 0.2, 0.5),
              role: DefaultRole.movable),
      ]),
      analysedAt: DateTime.utc(2026, 12, 18),
      applied: AppliedAnalysis(figures: [
        AppliedFigure(figure: const FigureId('a'), finding: 0),
        AppliedFigure(figure: const FigureId('b'), finding: 2),
      ], unmatched: [
        1
      ]),
    );
    expect(rejectFinding(stored, const FigureId('x')), isNull,
        reason: 'not matched to a finding');
    final rejected = rejectFinding(stored, const FigureId('b'))!;
    expect([for (final f in rejected.applied.figures) f.figure],
        [const FigureId('a')]);
    expect(rejected.rejectedFindings, [2]);
    expect(rejected.unmatchedFindings, [1]);
    expect(rejected.findingsToCut(), [1]);
    // Its figure is gone: the finding stays closed, a plain delete reopens.
    final reopened = reopenDeletedFindings(rejected, const {});
    expect(reopened.unmatchedFindings, [0, 1]);
    expect(reopened.rejectedFindings, [2]);
    // Rejections add up, sorted.
    expect(
        rejectFinding(rejected, const FigureId('a'))!.rejectedFindings, [0, 2]);
    // A finding listed as both unmatched and rejected (never written so) isn't offered.
    final both = StoredAnalysis(
        analysis: stored.analysis,
        analysedAt: stored.analysedAt,
        applied: AppliedAnalysis(unmatched: [1, 2], rejected: [2]));
    expect(both.findingsToCut(), [1]);
  });

  group('a description the family writes', () {
    test('marks every field it wrote as theirs when there was none', () {
      final written = figureDescriptionByFamily(null,
          FigureDescription(what: 'ein Hund', source: DescriptionSource.ai));
      expect(written.source, DescriptionSource.family);
      expect(written.editedByFamily, {FigureDescriptionField.what});
    });

    test('keeps the source and adds the fields it changed', () {
      final ai = DrawingDescription(
          title: 'Im Garten',
          summary: 'Ein Garten.',
          source: DescriptionSource.ai);
      final written = drawingDescriptionByFamily(
          ai,
          DrawingDescription(
              title: 'Unser Garten',
              summary: 'Ein Garten.',
              source: DescriptionSource.ai));
      expect(written.source, DescriptionSource.ai);
      expect(written.editedByFamily, {DrawingDescriptionField.title});
    });
  });
}
