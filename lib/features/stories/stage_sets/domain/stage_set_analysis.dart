// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/resources/resources.dart' show TagSet;

import 'stage_set.dart';

/// "Let the AI describe this stage set" (plan stage-set-drafts, Decision 4; owner, 2026-12-15):
/// one request with one image (the stage set's scenes as a contact sheet) and its figures'
/// names and descriptions as text; the answer is a description, tags, and a title and setting
/// suggestion. A description, not a story prompt. Pure Dart: the adapter in `data/` sends it
/// through `ai_access`.

/// The analysis's own format version, stored with each result; sent nowhere.
const stageSetAnalysisVersion = 1;

/// The tag categories of a stage set: the drawing level of the AI scan (ADR-0017), by their
/// English ids.
const stageSetTagCategories = [
  'theme',
  'setting',
  'style',
  'mood',
  'technique'
];

/// Asks the AI about a stage set. Implemented in `data/` on the `vision` slot.
abstract interface class StageSetAnalyzer {
  /// Throws a [StageSetAnalysisFailure].
  Future<StageSetAnalysis> analyze(StageSetAnalysisInput input);

  /// What [analyze] would cost; null when unknown. Throws a [StageSetAnalysisFailure] only for
  /// an image that can't be prepared.
  Future<StageSetAnalysisCost?> estimate(StageSetAnalysisInput input);
}

/// One placed figure as text: its [scene] (0 first), [name], stage [role] and description
/// words ([what], [summary], English [tags]). Never image data.
final class SceneFigureText {
  SceneFigureText({
    required this.scene,
    this.name,
    required this.role,
    this.what,
    this.summary,
    TagSet? tags,
  }) : tags = tags ?? TagSet.empty;

  final int scene;
  final String? name;
  final StageRole role;
  final String? what;
  final String? summary;
  final TagSet tags;
}

/// What is sent: the painted [scenes] (JPEGs of the whole screens, figures included, at most
/// [StageSetLimits.maxScreens]; the adapter lays them out as one contact sheet), the [ways]
/// between them (the direction from scene k to k+1), the placed [figures] as text and the app
/// [language] for the texts ('de' or 'en').
final class StageSetAnalysisInput {
  StageSetAnalysisInput({
    required List<Uint8List> scenes,
    List<ScreenDirection> ways = const [],
    List<SceneFigureText> figures = const [],
    required this.language,
  })  : scenes = List.unmodifiable(scenes),
        ways = List.unmodifiable(ways),
        figures = List.unmodifiable(figures) {
    if (scenes.isEmpty || scenes.length > StageSetLimits.maxScreens) {
      throw ArgumentError('1..${StageSetLimits.maxScreens} scenes, '
          'got ${scenes.length}');
    }
  }

  final List<Uint8List> scenes;
  final List<ScreenDirection> ways;
  final List<SceneFigureText> figures;
  final String language;
}

/// The cost range of a request, in USD.
final class StageSetAnalysisCost {
  const StageSetAnalysisCost({required this.minUsd, required this.maxUsd});

  final double minUsd;
  final double maxUsd;
}

/// The AI's answer, kept whole (owner, 2026-12-15: nothing the AI returns is cut or dropped):
/// texts in [language] ([summary], [title], [setting]; empty answers read as null), [tags] in
/// English as `category:word`, and whatever could not be mapped in [extras] as written.
final class StageSetAnalysis {
  StageSetAnalysis({
    this.summary,
    TagSet? tags,
    this.title,
    this.setting,
    Map<String, Object?> extras = const {},
    required this.model,
    this.costUsd,
    required this.language,
    this.formatVersion = stageSetAnalysisVersion,
  })  : tags = tags ?? TagSet.empty,
        extras = Map.unmodifiable(extras);

  final String? summary;
  final TagSet tags;
  final String? title;
  final String? setting;
  final Map<String, Object?> extras;
  final String model;
  final double? costUsd;
  final String language;
  final int formatVersion;
}

/// Why an analysis failed; one per failure of the AI gateway, plus an image that couldn't be
/// prepared (nothing was sent).
enum StageSetAnalysisProblem {
  notConnected,
  noConsent,
  invalidKey,
  noCredit,
  rateLimited,

  /// A free model's provider is busy (plan provider-port).
  freeModelBusy,
  offline,
  providerUnavailable,
  modelUnsupported,
  invalidOutput,
  imageUnusable,

  /// The answer came but couldn't be stored: the description it would replace was written by
  /// a newer app version and is left as it is (architecture review A8).
  notStored,

  /// The request or the answer held words not suitable for the audience (plan language-check).
  unsuitable,
}

/// The places of the texts the analysis sends (plan language-check): a placed figure's name,
/// what it is, its description and tags; ref: its place in [StageSetAnalysisInput.figures].
abstract final class StageSetTextKind {
  static const figureName = 'figureName';
}

/// A failed analysis; [dailyLimitResetsAt] is set when a free model's daily limit is reached.
/// For [StageSetAnalysisProblem.unsuitable] (plan language-check): [findings] name the places of
/// the words in the request (nothing was sent), or [words] are the answer's after the gateway's
/// word retry with the answer [kept] (paid for, never dropped); [audience] is the audience id.
final class StageSetAnalysisFailure implements Exception {
  const StageSetAnalysisFailure(this.problem,
      {this.dailyLimitResetsAt,
      this.findings = const [],
      this.words = const [],
      this.audience,
      this.kept});

  final StageSetAnalysisProblem problem;
  final DateTime? dailyLimitResetsAt;
  final List<({String kind, String? ref, List<String> words})> findings;
  final List<String> words;
  final String? audience;
  final StageSetAnalysis? kept;

  @override
  String toString() => 'StageSetAnalysisFailure(${problem.name})';
}

/// The fields an analysis fills: the stage set's own [title] and [setting] (only when empty), and
/// the [summary] and [tags] of its description.
enum StageSetField { title, setting, summary, tags }

/// A stage set's description (its own table, not the stage set format, Decision 5): the AI's
/// [summary] and [tags] (English), and the fields the family set itself
/// ([familyEdited], for all four [StageSetField]s): the AI never overwrites those.
final class StageSetDescription {
  StageSetDescription({
    this.summary,
    TagSet? tags,
    Set<StageSetField> familyEdited = const {},
  })  : tags = tags ?? TagSet.empty,
        familyEdited = Set.unmodifiable(familyEdited);

  static final empty = StageSetDescription();

  final String? summary;
  final TagSet tags;
  final Set<StageSetField> familyEdited;

  StageSetDescription copyWith({
    String? Function()? summary,
    TagSet? tags,
    Set<StageSetField>? familyEdited,
  }) =>
      StageSetDescription(
        summary: summary == null ? this.summary : summary(),
        tags: tags ?? this.tags,
        familyEdited: familyEdited ?? this.familyEdited,
      );
}

/// What an analysis changed in one field: the value [before] and the AI's [after] (a `String?`,
/// or a [TagSet] for tags).
final class StageSetChange {
  const StageSetChange(this.before, this.after);

  final Object? before;
  final Object? after;
}

/// What an analysis changed, per field (only fields whose value changed).
final class AppliedStageSetAnalysis {
  AppliedStageSetAnalysis(Map<StageSetField, StageSetChange> changes)
      : changes = Map.unmodifiable(changes);

  static final none = AppliedStageSetAnalysis(const {});

  final Map<StageSetField, StageSetChange> changes;
}

/// A stage set's stored description with its last analysis (null [analysis]: the family wrote
/// it without one).
final class StoredStageSetDescription {
  StoredStageSetDescription({
    required this.description,
    this.analysis,
    this.analysedAt,
    AppliedStageSetAnalysis? applied,
  }) : applied = applied ?? AppliedStageSetAnalysis.none;

  final StageSetDescription description;
  final StageSetAnalysis? analysis;
  final DateTime? analysedAt;
  final AppliedStageSetAnalysis applied;

  /// The value of [field] now: the stage set's title or setting, or the description's.
  static Object? valueOf(
          StageSetField field, StageSet set, StageSetDescription description) =>
      switch (field) {
        StageSetField.title => set.title,
        StageSetField.setting => set.setting,
        StageSetField.summary => description.summary,
        StageSetField.tags => description.tags,
      };

  /// Whether [field] offers an undo back to the value before the AI: the analysis changed it,
  /// it still holds the AI's value ([current]) and the family hasn't set it since (the rule of
  /// ADR-0017's results review). [afterRedo]: the field's last change in the open editor was a
  /// redo ([redoStageSetField]), whose family mark doesn't count: undo and redo take turns
  /// (plan exploration-fixes, Decision 4, as `AppliedFigure.canUndo` of `drawings`).
  bool canUndo(StageSetField field, Object? current, {bool afterRedo = false}) {
    final change = applied.changes[field];
    return change != null &&
        (afterRedo || !description.familyEdited.contains(field)) &&
        sameValue(current, change.after);
  }

  /// Whether [field] offers a redo of the AI's value: the analysis changed it and it holds the
  /// value from before the AI ([current]; after an undo, a hand edit to another value ends it).
  /// Never together with [canUndo].
  bool canRedo(StageSetField field, Object? current) {
    final change = applied.changes[field];
    return change != null &&
        !sameValue(change.before, change.after) &&
        sameValue(current, change.before);
  }

  /// The AI's value of [field], for a redo ([canRedo]; stored as the family's).
  Object? redone(StageSetField field) => applied.changes[field]?.after;
}

/// Whether [a] and [b] are the same field value (lists by their items, tags by [TagSet] ==).
bool sameValue(Object? a, Object? b) {
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
  return a == b;
}

/// The result of applying an analysis: the stage set (title and setting maybe filled), its
/// description and what changed.
typedef AppliedStageSet = ({
  StageSet set,
  StageSetDescription description,
  AppliedStageSetAnalysis applied,
});

/// Applies [analysis] to [set] and its [previous] description (Decision 5): the title and the
/// setting only where they are empty or still the previous analysis's value ([previousApplied])
/// and the family hasn't set them (the family's words win); the summary and the tags unless the
/// family set them. A value the AI left out changes nothing. Records each changed field's value
/// before and after; a field that still holds the previous analysis's value keeps that record's
/// value before (also when the AI answers the same again), so its undo goes back to the value
/// from before the AI first changed it.
AppliedStageSet applyStageSetAnalysis(
  StageSet set,
  StageSetDescription? previous,
  StageSetAnalysis analysis, {
  AppliedStageSetAnalysis? previousApplied,
}) {
  final description = previous ?? StageSetDescription.empty;
  final changes = <StageSetField, StageSetChange>{};
  bool open(StageSetField field, Object? current) {
    if (description.familyEdited.contains(field)) return false;
    // The description is only ever written by the AI or the family (whose fields are marked).
    if (field == StageSetField.summary) return true;
    final before = previousApplied?.changes[field];
    return current == null ||
        (before != null && sameValue(current, before.after));
  }

  // A field still holding the previous analysis's value stays the AI's: its change is carried
  // over, so the undo keeps going back to the value from before the AI first changed it.
  StageSetChange? carried(StageSetField field, Object? current) {
    final before = previousApplied?.changes[field];
    return before != null && sameValue(current, before.after) ? before : null;
  }

  String? text(StageSetField field, String? current, String? ai) {
    if (!open(field, current)) return current;
    final kept = carried(field, current);
    if (ai == null || ai == current) {
      if (kept != null) changes[field] = kept;
      return current;
    }
    final first = kept == null ? current : kept.before as String?;
    if (first != ai) changes[field] = StageSetChange(first, ai);
    return ai;
  }

  final title = text(StageSetField.title, set.title, analysis.title);
  final setting = text(StageSetField.setting, set.setting, analysis.setting);
  final summary =
      text(StageSetField.summary, description.summary, analysis.summary);
  var tags = description.tags;
  if (!description.familyEdited.contains(StageSetField.tags)) {
    final kept = carried(StageSetField.tags, tags);
    if (analysis.tags.isEmpty || sameValue(tags, analysis.tags)) {
      if (kept != null) changes[StageSetField.tags] = kept;
    } else {
      final first = kept == null ? tags : kept.before;
      if (!sameValue(first, analysis.tags)) {
        changes[StageSetField.tags] = StageSetChange(first, analysis.tags);
      }
      tags = analysis.tags;
    }
  }
  return (
    set: set.withChanges(title: title ?? '', setting: setting ?? ''),
    description: description.copyWith(summary: () => summary, tags: tags),
    applied: AppliedStageSetAnalysis(changes),
  );
}

/// Undoes [field] of [stored] on [set] (only while [StoredStageSetDescription.canUndo]): the
/// value before the AI, marked as the family's so a later analysis keeps it. Null when there is
/// nothing to undo.
({StageSet set, StageSetDescription description})? undoStageSetField(
    StageSet set, StoredStageSetDescription stored, StageSetField field,
    {bool afterRedo = false}) {
  final description = stored.description;
  if (!stored.canUndo(
      field, StoredStageSetDescription.valueOf(field, set, description),
      afterRedo: afterRedo)) {
    return null;
  }
  return _withValue(
      set, description, field, stored.applied.changes[field]!.before);
}

/// Redoes [field] of [stored] on [set] (only while [StoredStageSetDescription.canRedo]): the
/// AI's value put back, marked as the family's (plan exploration-fixes, Decision 4; no new
/// stored state). Null when there is nothing to redo.
({StageSet set, StageSetDescription description})? redoStageSetField(
    StageSet set, StoredStageSetDescription stored, StageSetField field) {
  final description = stored.description;
  if (!stored.canRedo(
      field, StoredStageSetDescription.valueOf(field, set, description))) {
    return null;
  }
  return _withValue(set, description, field, stored.redone(field));
}

/// [set] and [description] with [field] set to [value], marked as the family's.
({StageSet set, StageSetDescription description}) _withValue(StageSet set,
    StageSetDescription description, StageSetField field, Object? value) {
  final marked =
      description.copyWith(familyEdited: {...description.familyEdited, field});
  return switch (field) {
    StageSetField.title => (
        set: set.withChanges(title: value as String? ?? ''),
        description: marked
      ),
    StageSetField.setting => (
        set: set.withChanges(setting: value as String? ?? ''),
        description: marked
      ),
    StageSetField.summary => (
        set: set,
        description: marked.copyWith(summary: () => value as String?)
      ),
    StageSetField.tags => (
        set: set,
        description: marked.copyWith(tags: value as TagSet? ?? TagSet.empty)
      ),
  };
}

/// [description] with the family's [summary] or [tags] (null: unchanged), marking every field
/// whose value changes as the family's.
StageSetDescription familyEditedDescription(StageSetDescription description,
    {String? Function()? summary, TagSet? tags}) {
  final marks = {...description.familyEdited};
  if (summary != null && summary() != description.summary) {
    marks.add(StageSetField.summary);
  }
  if (tags != null && !sameValue(tags, description.tags)) {
    marks.add(StageSetField.tags);
  }
  return description.copyWith(
      summary: summary, tags: tags, familyEdited: marks);
}
