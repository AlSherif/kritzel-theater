// SPDX-License-Identifier: AGPL-3.0-or-later

import 'drawing_analysis.dart';
import 'figure.dart';
import 'ids.dart';
import 'metadata.dart';
import 'stored_analysis.dart';

// Whose value wins when the AI scan meets the family's values (ADR-0017, amendment 1 item 3):
// the family's value wins, a name the previous analysis set may be replaced, and a field that
// still holds the previous analysis's value keeps the value from before that analysis as its
// "before". Pure rules: the store (`DriftDrawingLibrary`) reads, calls them and writes the result
// in its transaction.

/// What applying one finding to a figure gives: the [figure] to store (null: unchanged), the
/// [description] to store (null: unchanged) and what changed ([applied]).
typedef FindingApplied = ({
  Figure? figure,
  FigureDescription? description,
  AppliedFigure applied,
});

/// Applies [finding] (index [index] in the analysis) to [figure] with its stored [description]:
/// the fields the family didn't set (a name also when it is still the name the [previous]
/// analysis set) and the description's fields the family didn't change. A field that still holds
/// the [previous] analysis's value keeps the value from before that analysis as its "before"
/// ([AppliedFigure.firstBefore]). A description this version can't read
/// ([descriptionReadable] false: a newer format) is left as it is.
FindingApplied applyFinding(Figure figure, FigureDescription? description,
    FigureFinding finding, int index, AppliedFigure? previous,
    {bool descriptionReadable = true}) {
  final previousAiName = previous?.aiName;
  final edited = figure.familyEdited;
  final aiName = normalizeName(finding.name);
  final nameIsAis = previousAiName != null && figure.name == previousAiName;
  final takeName = aiName != null &&
      aiName != figure.name &&
      (!edited.contains(FigureField.name) || nameIsAis);
  var role = figure.defaultRole;
  bool? sounds;
  var orientation = figure.orientation;
  if (!figure.isPlate) {
    if (finding.role case final r?
        when !edited.contains(FigureField.defaultRole)) {
      role = r;
    }
    if (finding.makesSounds case final s?
        when !edited.contains(FigureField.makesSounds)) {
      sounds = s;
    } else if (edited.contains(FigureField.makesSounds)) {
      sounds = figure.makesSounds;
    }
    if (finding.orientation case final o?
        when !edited.contains(FigureField.orientation)) {
      orientation = o;
    }
  }
  var updated = figure.withChanges(
    name: takeName ? aiName : null,
    defaultRole: role,
    makesSounds: sounds,
    orientation: orientation,
  );
  if (takeName && nameIsAis) {
    // The name was the previous analysis's: the new one is the AI's too.
    updated = updated
        .withFamilyEdited({...updated.familyEdited}..remove(FigureField.name));
  }
  final changed = figure.changedFields(updated);
  final fields = <FigureField, Change<Object?>>{
    for (final field in FigureField.values)
      if (changed.contains(field) ||
          (previous?.canUndo(figure, field) ?? false))
        field: Change(
            previous == null
                ? figureFieldValue(figure, field)
                : previous.firstBefore(figure, field),
            figureFieldValue(updated, field)),
  };
  final before = description;
  final described = FigureDescription.of(finding);
  final empty =
      !FigureDescriptionField.values.any(described.has) || !descriptionReadable;
  final after = empty ? before : before?.mergedWith(described) ?? described;
  final first = previous?.firstBeforeDescription(before) ?? before;
  final descriptionChange =
      after == before && first == before ? null : Change(first, after);
  return (
    figure: changed.isEmpty ? null : updated,
    description: after != before ? after : null,
    applied: AppliedFigure(
        figure: figure.id,
        finding: index,
        fields: fields,
        description: descriptionChange),
  );
}

/// Applies a per-figure [assessment] ("Ask the AI again", plan ask-the-ai-again) to [figure]
/// with its stored [description] by the scan's rules ([applyFinding]): only the fields the
/// family didn't set, the family's name always kept, the AI's earlier values replaced; a field
/// that still holds the [previous] AI value ([latestApplied]) keeps the value from before the AI
/// first changed it as its "before", so the undo goes back to the family's value or the
/// figure's first one. The colours stay the measured ones: the assessment has none.
FindingApplied applyAssessment(Figure figure, FigureDescription? description,
        FigureAssessment assessment, AppliedFigure? previous,
        {bool descriptionReadable = true}) =>
    applyFinding(figure, description, assessment.finding, 0, previous,
        descriptionReadable: descriptionReadable);

/// What applying an analysis's drawing findings to the drawing's stored description gives: the
/// description [after] it and what changed ([change]; null: nothing to record or store). The
/// store writes [after] when [change] isn't null.
typedef DrawingFindingsApplied = ({
  DrawingDescription? after,
  Change<DrawingDescription?>? change,
});

/// Applies [findings] to the drawing's stored [description] (the family's fields win, as for a
/// figure, [FigureDescription.mergedWith]); [previous] is the previous analysis's record, whose
/// values keep their "before". A description this version can't read ([descriptionReadable]
/// false) is left as it is.
DrawingFindingsApplied applyDrawingFindings(DrawingDescription? description,
    DrawingFindings findings, AppliedAnalysis? previous,
    {bool descriptionReadable = true}) {
  final before = description;
  final described = DrawingDescription.of(findings);
  final after =
      !DrawingDescriptionField.values.any(described.has) || !descriptionReadable
          ? before
          : before?.mergedWith(described) ?? described;
  // While a field still holds the previous analysis's value, its "before" stays the value
  // from before the AI first changed it.
  final first = previous?.firstBeforeDrawing(before) ?? before;
  return (
    after: after,
    change: after == before && first == before ? null : Change(first, after),
  );
}

/// [stored] with the findings of the figures that no longer exist (not in [existing]) open
/// again, so a new cut of them can take them; [stored] itself if all its figures exist. A
/// finding the family put back into the background ([AppliedAnalysis.rejected]) stays closed
/// (plan exploration-fixes, Decision 1).
StoredAnalysis reopenDeletedFindings(
    StoredAnalysis stored, Set<FigureId> existing) {
  final applied = stored.applied;
  final gone = [
    for (final f in applied.figures)
      if (!existing.contains(f.figure)) f
  ];
  if (gone.isEmpty) return stored;
  return StoredAnalysis(
    analysis: stored.analysis,
    analysedAt: stored.analysedAt,
    applied: AppliedAnalysis(
      drawing: applied.drawing,
      figures: [
        for (final f in applied.figures)
          if (existing.contains(f.figure)) f
      ],
      unmatched: {
        ...applied.unmatched,
        for (final f in gone)
          if (!applied.rejected.contains(f.finding)) f.finding,
      }.toList()
        ..sort(),
      rejected: applied.rejected,
      unknown: applied.unknown,
    ),
  );
}

/// [stored] with the finding of [figure] rejected: the family put the figure back into the
/// background ("Not a figure"), so its finding is never offered again for this analysis (plan
/// exploration-fixes, Decision 1). Null when [figure] isn't matched to a finding in [stored].
StoredAnalysis? rejectFinding(StoredAnalysis stored, FigureId figure) {
  final applied = stored.applied;
  final match = applied.of(figure);
  if (match == null) return null;
  return StoredAnalysis(
    analysis: stored.analysis,
    analysedAt: stored.analysedAt,
    applied: AppliedAnalysis(
      drawing: applied.drawing,
      figures: [
        for (final f in applied.figures)
          if (f.figure != figure) f
      ],
      unmatched: [
        for (final i in applied.unmatched)
          if (i != match.finding) i
      ],
      rejected: {...applied.rejected, match.finding}.toList(),
      unknown: applied.unknown,
    ),
  );
}

/// A figure's [description] as the family writes it over the stored [previous] one: the
/// previous source stays (family if none) and every field the family wrote or changed is
/// marked as theirs.
FigureDescription figureDescriptionByFamily(
        FigureDescription? previous, FigureDescription description) =>
    description.copyWith(
        source: previous?.source ?? DescriptionSource.family,
        editedByFamily: {
          ...?previous?.editedByFamily,
          ...previous == null
              ? {
                  for (final f in FigureDescriptionField.values)
                    if (description.has(f)) f
                }
              : previous.changedFields(description),
        });

/// A drawing's [description] as the family writes it over the stored [previous] one, by the
/// rule of [figureDescriptionByFamily].
DrawingDescription drawingDescriptionByFamily(
        DrawingDescription? previous, DrawingDescription description) =>
    description.copyWith(
        source: previous?.source ?? DescriptionSource.family,
        editedByFamily: {
          ...?previous?.editedByFamily,
          ...previous == null
              ? {
                  for (final f in DrawingDescriptionField.values)
                    if (description.has(f)) f
                }
              : previous.changedFields(description),
        });
