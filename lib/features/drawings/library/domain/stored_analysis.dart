// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

import 'description_vocabulary.dart';
import 'drawing_analysis.dart';
import 'finding_match.dart' show boxCentre;
import 'figure.dart';
import 'ids.dart';
import 'metadata.dart';

/// One value the AI scan set: the value [before] it and the AI's ([after]), so the review can
/// put the family's value back (plan 5).
final class Change<T> {
  const Change(this.before, this.after);

  final T before;
  final T after;

  @override
  bool operator ==(Object other) =>
      other is Change && other.before == before && other.after == after;

  @override
  int get hashCode => Object.hash(before, after);

  @override
  String toString() => 'Change($before → $after)';
}

/// What the AI scan set on one figure it matched to its [finding] (the index in
/// [DrawingAnalysis.figures]): per field the value before and the AI's ([fields]: a name is a
/// `String?`, a default role a [DefaultRole], "makes sounds" a `bool`, an orientation a
/// `FigureOrientation`), and its description. A field the family set itself is not changed and
/// not listed; a match that changed nothing is still listed.
final class AppliedFigure {
  AppliedFigure({
    required this.figure,
    required this.finding,
    Map<FigureField, Change<Object?>> fields = const {},
    this.description,
    UnknownFields unknown = const {},
    UnknownFields unknownFields = const {},
  })  : fields = Map.unmodifiable(fields),
        unknown = Map.unmodifiable(unknown),
        unknownFields = Map.unmodifiable(unknownFields);

  final FigureId figure;
  final int finding;
  final Map<FigureField, Change<Object?>> fields;
  final Change<FigureDescription?>? description;

  /// The keys of a stored entry this version doesn't know, and the changes of [fields] it
  /// doesn't know (by their stored name), each written back unchanged (ADR-0026, rule 2; plan
  /// glow-tags).
  final UnknownFields unknown;
  final UnknownFields unknownFields;

  /// The name the AI set, if it set one.
  String? get aiName => fields[FigureField.name]?.after as String?;

  /// The value [field] had before the AI set it; null if the AI didn't change it (or it was
  /// empty: a name).
  Object? beforeValue(FigureField field) => fields[field]?.before;

  /// Whether the results review offers to put [field] of [current] back to its value before
  /// the AI (plan ai-results-review, Decision 2): the AI changed it, [current] still holds the
  /// AI's value and the family hasn't set it since. [afterRedo]: the field's last change in the
  /// open fields was a [redone] value, whose family mark doesn't count (plan ai-review-fixes,
  /// Decision 4: undo and redo take turns).
  bool canUndo(Figure current, FigureField field, {bool afterRedo = false}) {
    final change = fields[field];
    if (change == null ||
        change.before == change.after ||
        (!afterRedo && current.familyEdited.contains(field))) {
      return false;
    }
    return figureFieldValue(current, field) == change.after;
  }

  /// Whether the results review offers to put the AI's value of [field] back (plan
  /// ai-review-fixes, Decision 4): the AI changed it and [current] holds the value from before
  /// the AI (after an undo; a hand edit to another value ends it). Never together with
  /// [canUndo].
  bool canRedo(Figure current, FigureField field) {
    final change = fields[field];
    if (change == null || change.before == change.after) return false;
    return figureFieldValue(current, field) == change.before;
  }

  /// The AI's value of [field], for a redo ([canRedo]; to be stored as the family's).
  Object? redone(FigureField field) => fields[field]?.after;

  /// Whether [field] of the figure's [current] description can be put back to its value before
  /// the AI, by the same rule as [canUndo].
  bool canUndoDescription(
      FigureDescription? current, FigureDescriptionField field,
      {bool afterRedo = false}) {
    final after = description?.after;
    if (after == null ||
        current == null ||
        after.sameField(field, description!.before) ||
        (!afterRedo && current.editedByFamily.contains(field))) {
      return false;
    }
    return current.sameField(field, after);
  }

  /// [current] with [field] put back to its value before the AI (to be stored as the family's).
  FigureDescription undoneDescription(
          FigureDescription current, FigureDescriptionField field) =>
      current.withFieldFrom(field, description?.before);

  /// Whether the AI's value of [field] can be put back into the figure's [current] description,
  /// by the rule of [canRedo].
  bool canRedoDescription(
      FigureDescription? current, FigureDescriptionField field) {
    final after = description?.after;
    if (after == null ||
        current == null ||
        after.sameField(field, description!.before)) {
      return false;
    }
    return current.sameField(field, description!.before);
  }

  /// [current] with the AI's value of [field] put back (to be stored as the family's).
  FigureDescription redoneDescription(
          FigureDescription current, FigureDescriptionField field) =>
      current.withFieldFrom(field, description?.after);

  /// Whether the words of [categories] in the figure's [current] tags can be put back to the
  /// words they had before the AI (plan glow-tags: the light and glow fields, a part of the
  /// tags field), by the rule of [canUndoDescription]: the AI changed them, [current] still
  /// holds the AI's words there and the family hasn't edited the tags since ([afterRedo]: the
  /// last change was a [redoneTags]).
  bool canUndoTags(FigureDescription? current, List<TagCategory> categories,
      {bool afterRedo = false}) {
    final after = description?.after?.tags;
    if (after == null ||
        current == null ||
        after.sameIn(_tagsBefore, categories) ||
        (!afterRedo &&
            current.editedByFamily.contains(FigureDescriptionField.tags))) {
      return false;
    }
    return current.tags.sameIn(after, categories);
  }

  /// [current] with the words of [categories] put back to those before the AI (to be stored as
  /// the family's).
  FigureDescription undoneTags(
          FigureDescription current, List<TagCategory> categories) =>
      _withTags(
          current, current.tags.withCategoriesFrom(_tagsBefore, categories));

  /// Whether the AI's words of [categories] can be put back into the figure's [current] tags,
  /// by the rule of [canRedoDescription].
  bool canRedoTags(FigureDescription? current, List<TagCategory> categories) {
    final after = description?.after?.tags;
    if (after == null ||
        current == null ||
        after.sameIn(_tagsBefore, categories)) {
      return false;
    }
    return current.tags.sameIn(_tagsBefore, categories);
  }

  /// [current] with the AI's words of [categories] put back (to be stored as the family's).
  FigureDescription redoneTags(
          FigureDescription current, List<TagCategory> categories) =>
      _withTags(
          current,
          current.tags.withCategoriesFrom(
              description?.after?.tags ?? TagSet.empty, categories));

  TagSet get _tagsBefore => description?.before?.tags ?? TagSet.empty;

  static FigureDescription _withTags(FigureDescription current, TagSet tags) =>
      current.withFieldFrom(FigureDescriptionField.tags,
          FigureDescription(tags: tags, source: current.source));

  /// The value "before" a new analysis records for [field] of [current]: while [current] still
  /// holds this analysis's value ([canUndo]), the value from before this analysis, so an undo
  /// after analysing again goes back to the value from before the AI first changed it, not to
  /// an earlier AI value (code review of PR #86); otherwise [current]'s value.
  Object? firstBefore(Figure current, FigureField field) =>
      canUndo(current, field)
          ? fields[field]!.before
          : figureFieldValue(current, field);

  /// [current] with every field that still holds this analysis's value
  /// ([canUndoDescription]) put back to its value before it: the "before" a new analysis
  /// records, by the rule of [firstBefore].
  FigureDescription? firstBeforeDescription(FigureDescription? current) {
    if (current == null) return null;
    var first = current;
    for (final field in FigureDescriptionField.values) {
      if (canUndoDescription(current, field)) {
        first = first.withFieldFrom(field, description!.before);
      }
    }
    return first;
  }
}

/// The value of [field] on [figure].
Object? figureFieldValue(Figure figure, FigureField field) => switch (field) {
      FigureField.name => figure.name,
      FigureField.defaultRole => figure.defaultRole,
      FigureField.makesSounds => figure.makesSounds,
      FigureField.orientation => figure.orientation,
    };

/// What one apply of an analysis changed: the drawing's description, the figures it matched,
/// the findings it left unmatched (for the cut assist) and the findings the family put back
/// into the background (plan exploration-fixes, Decision 1).
final class AppliedAnalysis {
  AppliedAnalysis({
    this.drawing,
    List<AppliedFigure> figures = const [],
    List<int> unmatched = const [],
    List<int> rejected = const [],
    UnknownFields unknown = const {},
  })  : figures = List.unmodifiable(figures),
        unmatched = List.unmodifiable(unmatched),
        rejected = List.unmodifiable([...rejected]..sort()),
        unknown = Map.unmodifiable(unknown);

  /// Nothing applied yet.
  static final none = AppliedAnalysis();

  /// The stored record's fields this version doesn't know, written back unchanged (ADR-0026,
  /// rule 2; plan glow-tags).
  final UnknownFields unknown;

  final Change<DrawingDescription?>? drawing;
  final List<AppliedFigure> figures;

  /// Indices in [DrawingAnalysis.figures] no figure was matched to (never a [rejected] one).
  final List<int> unmatched;

  /// Indices in [DrawingAnalysis.figures] whose figure the family put back into the background
  /// ("Not a figure"), sorted: never offered again, neither by the cut assist nor by
  /// [reopenDeletedFindings]. A new analysis starts without them.
  final List<int> rejected;

  /// Whether [field] of the drawing's [current] description can be put back to its value
  /// before the AI, by the rule of [AppliedFigure.canUndo].
  bool canUndoDrawing(
      DrawingDescription? current, DrawingDescriptionField field,
      {bool afterRedo = false}) {
    final after = drawing?.after;
    if (after == null ||
        current == null ||
        after.sameField(field, drawing!.before) ||
        (!afterRedo && current.editedByFamily.contains(field))) {
      return false;
    }
    return current.sameField(field, after);
  }

  /// [current] with [field] put back to its value before the AI (to be stored as the family's).
  DrawingDescription undoneDrawing(
          DrawingDescription current, DrawingDescriptionField field) =>
      current.withFieldFrom(field, drawing?.before);

  /// Whether the AI's value of [field] can be put back into the drawing's [current]
  /// description, by the rule of [AppliedFigure.canRedo].
  bool canRedoDrawing(
      DrawingDescription? current, DrawingDescriptionField field) {
    final after = drawing?.after;
    if (after == null ||
        current == null ||
        after.sameField(field, drawing!.before)) {
      return false;
    }
    return current.sameField(field, drawing!.before);
  }

  /// [current] with the AI's value of [field] put back (to be stored as the family's).
  DrawingDescription redoneDrawing(
          DrawingDescription current, DrawingDescriptionField field) =>
      current.withFieldFrom(field, drawing?.after);

  /// The drawing's "before" a new analysis records, by the rule of
  /// [AppliedFigure.firstBeforeDescription].
  DrawingDescription? firstBeforeDrawing(DrawingDescription? current) {
    if (current == null) return null;
    var first = current;
    for (final field in DrawingDescriptionField.values) {
      if (canUndoDrawing(current, field)) {
        first = first.withFieldFrom(field, drawing!.before);
      }
    }
    return first;
  }

  /// The entry of [figure], or null if the analysis wasn't applied to it.
  AppliedFigure? of(FigureId figure) {
    for (final f in figures) {
      if (f.figure == figure) return f;
    }
    return null;
  }
}

/// The scan record of one drawing (ADR-0017 as amended by plan ai-scan): the AI's answer as the
/// parser kept it ([analysis], extras included), when it was made and what applying it changed.
/// One per drawing; analysing again replaces it. Text only: no image data, no prompt.
final class StoredAnalysis {
  StoredAnalysis(
      {required this.analysis,
      required this.analysedAt,
      required this.applied});

  final DrawingAnalysis analysis;
  final DateTime analysedAt;
  final AppliedAnalysis applied;

  /// The findings no figure was matched to (indices in [DrawingAnalysis.figures]).
  List<int> get unmatchedFindings => applied.unmatched;

  /// The findings the family put back into the background ([AppliedAnalysis.rejected]).
  List<int> get rejectedFindings => applied.rejected;

  /// The [unmatchedFindings] the cut assist can cut out (plan ai-cut-assist): those with a box,
  /// except a background finding whose centre lies in one of the [background] boxes (the
  /// drawing's saved background figures, in 0..1): that is the saved figure, and "Cut more"
  /// leaves it out too (`assistCut`). Background plates are not passed: they are never matched.
  /// A [rejectedFindings] one is never offered.
  List<int> findingsToCut({Iterable<NormRect> background = const []}) => [
        for (final i in unmatchedFindings)
          if (i >= 0 &&
              i < analysis.figures.length &&
              !applied.rejected.contains(i))
            if (analysis.figures[i] case FigureFinding(:final box?, :final role)
                when role != DefaultRole.fixed ||
                    !background.any((b) => _holds(b, boxCentre(box))))
              i
      ];

  static bool _holds(NormRect box, NormPoint p) =>
      p.x >= box.x0 && p.x <= box.x1 && p.y >= box.y0 && p.y <= box.y1;
}

/// A figure's parts field: its [parts] and its [mouth] (plan mouths: the mouth belongs to the
/// parts field).
typedef PartsValue = ({List<PartFinding> parts, NormRect? mouth});

/// The parts record of one figure (plan figure-parts, ADR-0017 as amended): the AI's answer as
/// the parser kept it ([result], extras and the mouth included), when it was made and the
/// figure's parts and mouth [before] it ([beforeMouth]). One per figure; finding parts again
/// replaces it. Text only: no image data, no prompt. [unknown] and [beforeUnknown] hold the
/// fields of the stored record a newer app wrote (ADR-0026), kept as they were.
final class StoredParts {
  StoredParts(
      {required this.result,
      required this.analysedAt,
      List<PartFinding> before = const [],
      this.beforeMouth,
      UnknownFields unknown = const {},
      UnknownFields beforeUnknown = const {}})
      : before = List.unmodifiable(before),
        unknown = Map.unmodifiable(unknown),
        beforeUnknown = Map.unmodifiable(beforeUnknown);

  final FigureParts result;
  final DateTime analysedAt;

  /// The figure's parts before the AI set them: before this run, or before an earlier run
  /// while the parts still held that run's answer ([firstBefore]).
  final List<PartFinding> before;

  /// The figure's mouth before the AI set it, by the rule of [before].
  final NormRect? beforeMouth;

  /// Unknown fields of the record's answer part and of its "before" part (ADR-0026).
  final UnknownFields unknown;
  final UnknownFields beforeUnknown;

  FigureDescription get _after => FigureDescription(
      parts: result.parts, mouth: result.mouth, source: DescriptionSource.ai);

  FigureDescription get _before => FigureDescription(
      parts: before, mouth: beforeMouth, source: DescriptionSource.family);

  /// Whether the parts row offers to put the parts of [current] back to [before], by the undo
  /// rule of [AppliedFigure.canUndo] with the parts list as one field: they still are the AI's
  /// answer, the family hasn't changed them since ([afterRedo]: or only by a redo), and the
  /// answer changed them.
  bool canUndo(FigureDescription? current, {bool afterRedo = false}) =>
      current != null &&
      (afterRedo ||
          !current.editedByFamily.contains(FigureDescriptionField.parts)) &&
      current.sameField(FigureDescriptionField.parts, _after) &&
      !_after.sameField(FigureDescriptionField.parts, _before);

  /// [current] with its parts put back to [before] (to be stored as the family's).
  FigureDescription undone(FigureDescription current) =>
      current.withFieldFrom(FigureDescriptionField.parts, _before);

  /// Whether the parts row offers to put the AI's answer back, by the redo rule of
  /// [AppliedFigure.canRedo]: [current]'s parts are [before] and the answer changed them.
  bool canRedo(FigureDescription? current) =>
      current != null &&
      current.sameField(FigureDescriptionField.parts, _before) &&
      !_after.sameField(FigureDescriptionField.parts, _before);

  /// [current] with the AI's parts put back (to be stored as the family's).
  FigureDescription redone(FigureDescription current) => current.withFieldFrom(
      FigureDescriptionField.parts,
      FigureDescription(
          parts: result.parts,
          mouth: result.mouth,
          source: DescriptionSource.family));

  /// The "before" a new run records for the figure's [current] parts and mouth: [before] and
  /// [beforeMouth] while they still are this run's answer ([canUndo]), else [current]'s (the
  /// rule of [AppliedFigure.firstBefore]).
  PartsValue firstBefore(FigureDescription? current) => canUndo(current)
      ? (parts: before, mouth: beforeMouth)
      : (parts: current?.parts ?? const [], mouth: current?.mouth);
}

/// The assessment record of one figure (plan ask-the-ai-again, ADR-0017 as amended): the AI's
/// latest answer for it as the parser kept it ([assessment], extras included), when it came and
/// what applying it changed ([applied], by the rules of the scan's [AppliedFigure]: the value
/// before and the AI's per changed field, for the undo; [AppliedFigure.finding] is 0, the one
/// figure answered). One per figure; asking again replaces it. Text only: no image data, no
/// prompt. [unknown] and [appliedUnknown] hold the fields of the stored record a newer app
/// wrote (ADR-0026), kept as they were.
final class StoredAssessment {
  StoredAssessment(
      {required this.assessment,
      required this.assessedAt,
      required this.applied,
      UnknownFields unknown = const {},
      UnknownFields appliedUnknown = const {}})
      : unknown = Map.unmodifiable(unknown),
        appliedUnknown = Map.unmodifiable(appliedUnknown);

  final FigureAssessment assessment;
  final DateTime assessedAt;
  final AppliedFigure applied;
  final UnknownFields unknown;
  final UnknownFields appliedUnknown;
}

/// What the AI last set on [figure], for the undo and the next apply's "before": the entry of
/// the drawing's [scan] record or the figure's [assessment] record, whichever came later (an
/// assessment answers the figure as it is now; a later scan of the whole drawing replaces what
/// it set). Null when neither has one.
AppliedFigure? latestApplied(FigureId figure,
    {StoredAnalysis? scan, StoredAssessment? assessment}) {
  final scanned = scan?.applied.of(figure);
  if (assessment == null || assessment.applied.figure != figure) {
    return scanned;
  }
  if (scanned == null || !scan!.analysedAt.isAfter(assessment.assessedAt)) {
    return assessment.applied;
  }
  return scanned;
}
