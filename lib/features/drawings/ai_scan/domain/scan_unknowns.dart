// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../library/library_model.dart';

/// One thing an AI scan said that the app doesn't use yet (ADR-0026, rule 4): a field the
/// parser kept in an answer's extras, or a tag of a category the app doesn't know. [figure] is
/// the figure's place in the answer (from 1) and [figureName] its name, both null for the
/// picture and the answer as a whole; [field] the field's name as the AI wrote it (a tag
/// category as `tags.<category>`); [value] its value as the AI wrote it.
final class ScanUnknown {
  const ScanUnknown(
      {this.figure, this.figureName, required this.field, required this.value});

  final int? figure;
  final String? figureName;
  final String field;
  final Object? value;

  /// The value as text (a list's words joined by commas).
  String get valueText => switch (value) {
        null => '',
        final Iterable<Object?> list => list.join(', '),
        final other => '$other',
      };
}

/// Everything [analysis] holds that the app doesn't use: the answer's, the picture's and each
/// figure's extras and unknown tag categories, in the answer's order. Nothing was cut or dropped
/// when the answer was read (ADR-0017); this only lists it.
List<ScanUnknown> scanUnknownsOf(DrawingAnalysis analysis) {
  List<ScanUnknown> of(AnswerExtras extras, Map<String, List<String>> tags,
          {int? figure, String? name}) =>
      [
        for (final MapEntry(:key, :value) in extras.entries)
          ScanUnknown(
              figure: figure, figureName: name, field: key, value: value),
        for (final MapEntry(:key, :value) in tags.entries)
          ScanUnknown(
              figure: figure,
              figureName: name,
              field: key.isEmpty ? 'tags' : 'tags.$key',
              value: value),
      ];
  return [
    ...of(analysis.extras, const {}),
    ...of(analysis.drawing.extras, analysis.drawing.tags.extra),
    for (final (i, figure) in analysis.figures.indexed)
      ...of(figure.extras, figure.tags.extra, figure: i + 1, name: figure.name),
  ];
}

/// Everything an [assessment] of one figure (plan ask-the-ai-again) holds that the app doesn't
/// use: its extras and unknown tag categories, listed as the scan's ([scanUnknownsOf]) under
/// the figure's [name].
List<ScanUnknown> assessmentUnknownsOf(FigureAssessment assessment,
        {String? name}) =>
    [
      for (final MapEntry(:key, :value) in assessment.finding.extras.entries)
        ScanUnknown(figure: 1, figureName: name, field: key, value: value),
      for (final MapEntry(:key, :value)
          in assessment.finding.tags.extra.entries)
        ScanUnknown(
            figure: 1,
            figureName: name,
            field: key.isEmpty ? 'tags' : 'tags.$key',
            value: value),
    ];
