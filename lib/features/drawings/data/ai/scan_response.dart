// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../domain/drawing_analysis.dart';
import '../../domain/figure.dart';
import '../../domain/figure_orientation.dart';
import '../../domain/metadata.dart';
import 'answer_reading.dart';
import 'scan_request.dart';

/// Reads a scan answer ([json], already checked by the gateway: an object with short strings)
/// into a [DrawingAnalysis]. Lenient per field: a box is clamped to 0..1 and its corners are
/// swapped when inverted, a figure without a usable box is dropped, an unknown enum value is
/// null, unknown tag categories and colours are dropped, texts are cut to their limits. Throws
/// [AnalysisInvalidOutput] when the answer has no `figures` list. [convention] defaults to the
/// model's ([boxConventionOf]).
DrawingAnalysis parseScan(
  Map<String, Object?> json, {
  required String model,
  double? costUsd,
  required String language,
  BoxConvention? convention,
}) {
  final figures = json['figures'];
  if (figures is! List) throw const AnalysisInvalidOutput();
  final boxes = convention ?? boxConventionOf(model);
  return DrawingAnalysis(
    formatVersion: scanFormatVersion,
    model: model,
    costUsd: costUsd,
    language: language,
    drawing: _drawing(json['drawing']),
    figures: [
      for (final figure in figures)
        if (_figure(figure, boxes) case final finding?) finding,
    ].take(AnalysisLimits.maxFigures).toList(),
  );
}

DrawingFindings _drawing(Object? value) {
  if (value is! Map) return DrawingFindings();
  return DrawingFindings(
    title: readText(value['title'], AnalysisLimits.maxTitleLength),
    summary: readText(value['summary'], AnalysisLimits.maxSummaryLength),
    tags: readTags(value['tags'], TagCategory.drawingCategories),
    stageSetTitle:
        readText(value['stageSetTitle'], AnalysisLimits.maxTitleLength),
    setting: readText(value['setting'], AnalysisLimits.maxSettingLength),
  );
}

FigureFinding? _figure(Object? value, BoxConvention convention) {
  if (value is! Map) return null;
  final box = readBox(value['box'], convention);
  if (box == null) return null;
  return FigureFinding(
    box: box,
    name: readText(value['name'], AnalysisLimits.maxNameLength),
    role: readEnum(value['role'], DefaultRole.values),
    makesSounds: readBool(value['makesSounds']),
    orientation: _orientation(value['view'], value['heading']),
    sizeClass: readEnum(value['sizeClass'], SizeClass.values),
    what: readText(value['what'], AnalysisLimits.maxWhatLength),
    summary: readText(value['summary'], AnalysisLimits.maxSummaryLength),
    tags: readTags(value['tags'], TagCategory.figureCategories),
    colours: _colours(value['colours']),
  );
}

/// The orientation of a view name and, for a top view, its heading; null when unknown or a
/// top view without a heading.
FigureOrientation? _orientation(Object? view, Object? heading) =>
    switch (view) {
      'side_left' => FigureOrientation.sideLeft,
      'side_right' => FigureOrientation.sideRight,
      'front' => FigureOrientation.front,
      'none' => FigureOrientation.none,
      'top' when heading is num && heading.isFinite =>
        FigureOrientation.top(heading.round()),
      _ => null,
    };

List<ColourWord> _colours(Object? value) {
  if (value is! List) return const [];
  final colours = <ColourWord>[];
  for (final item in value) {
    final colour = readEnum(item, ColourWord.values);
    if (colour != null && !colours.contains(colour)) colours.add(colour);
    if (colours.length == AnalysisLimits.maxColours) break;
  }
  return colours;
}
