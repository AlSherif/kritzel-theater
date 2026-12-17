// SPDX-License-Identifier: AGPL-3.0-or-later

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
  }) : fields = Map.unmodifiable(fields);

  final FigureId figure;
  final int finding;
  final Map<FigureField, Change<Object?>> fields;
  final Change<FigureDescription?>? description;

  /// The name the AI set, if it set one.
  String? get aiName => fields[FigureField.name]?.after as String?;
}

/// What one apply of an analysis changed: the drawing's description, the figures it matched and
/// the findings it left unmatched (stored for the cut assist of plan 4, not shown yet).
final class AppliedAnalysis {
  AppliedAnalysis({
    this.drawing,
    List<AppliedFigure> figures = const [],
    List<int> unmatched = const [],
  })  : figures = List.unmodifiable(figures),
        unmatched = List.unmodifiable(unmatched);

  /// Nothing applied yet.
  static final none = AppliedAnalysis();

  final Change<DrawingDescription?>? drawing;
  final List<AppliedFigure> figures;

  /// Indices in [DrawingAnalysis.figures] no figure was matched to.
  final List<int> unmatched;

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

  /// The [unmatchedFindings] the cut assist can cut out (plan ai-cut-assist): those with a box,
  /// except a background finding whose centre lies in one of the [background] boxes (the
  /// drawing's saved background figures, in 0..1): that is the saved figure, and "Cut more"
  /// leaves it out too (`assistCut`). Background plates are not passed: they are never matched.
  List<int> findingsToCut({Iterable<NormRect> background = const []}) => [
        for (final i in unmatchedFindings)
          if (i >= 0 && i < analysis.figures.length)
            if (analysis.figures[i] case FigureFinding(:final box?, :final role)
                when role != DefaultRole.fixed ||
                    !background.any((b) => _holds(b, boxCentre(box))))
              i
      ];

  static bool _holds(NormRect box, NormPoint p) =>
      p.x >= box.x0 && p.x <= box.x1 && p.y >= box.y0 && p.y <= box.y1;
}
