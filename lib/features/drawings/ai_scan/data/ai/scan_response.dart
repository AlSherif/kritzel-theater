// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../../library/library.dart';
import '../../domain/drawing_analyzer.dart';
import 'answer_reading.dart';
import 'scan_request.dart';

/// Reads a scan answer ([json], already checked by the gateway: an object whose strings fit
/// their stores, [scanFieldLimits]) into a [DrawingAnalysis]. Nothing is cut or dropped (owner, 2026-12-15): texts
/// are only trimmed; every figure is kept, also beyond the 24 asked for; a box is clamped to 0..1
/// and its corners swapped when inverted, and a figure whose box is unusable is kept without a
/// box; whatever can't be mapped (an unknown word for a choice, a value of the wrong type, a field
/// the format doesn't have, the box as written when it was changed) is kept in the extras of the
/// figure, the drawing or the analysis; tags of unknown categories are kept in [TagSet.extra].
/// Throws [AnalysisInvalidOutput] when the answer has no `figures` list. [convention] defaults to
/// the model's ([boxConventionOf]).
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
  final top = FieldReader(json, boxes)
    ..markRead('figures')
    ..markRead('drawing');
  final notObjects = [
    for (final figure in figures)
      if (figure is! Map) figure
  ];
  if (notObjects.isNotEmpty) top.addExtra('figures', notObjects);
  return DrawingAnalysis(
    formatVersion: scanFormatVersion,
    model: model,
    costUsd: costUsd,
    language: language,
    drawing: _drawing(json['drawing'], boxes, top),
    figures: [
      for (final figure in figures)
        if (figure is Map) readFigureFinding(FieldReader(figure, boxes)),
    ],
    extras: top.extras,
  );
}

/// The drawing's findings; a `drawing` value that isn't an object goes into [top]'s extras.
DrawingFindings _drawing(Object? value, BoxConvention boxes, FieldReader top) {
  if (value is! Map) {
    if (value != null) top.addExtra('drawing', value);
    return DrawingFindings();
  }
  final read = FieldReader(value, boxes);
  return DrawingFindings(
    title: read.text('title'),
    summary: read.text('summary'),
    tags: read.tags('tags'),
    stageSetTitle: read.text('stageSetTitle'),
    setting: read.text('setting'),
    extras: read.extras,
  );
}

/// One figure of an answer as [read] holds it (shared with the per-figure assessment, plan
/// ask-the-ai-again: there the answer has no `box` and no `colours`, which then read as none).
FigureFinding readFigureFinding(FieldReader read) => FigureFinding(
      box: read.box('box'),
      name: read.text('name'),
      role: read.choice('role', DefaultRole.values),
      makesSounds: read.flag('makesSounds'),
      orientation: _orientation(read),
      sizeClass: read.choice('sizeClass', SizeClass.values),
      what: read.text('what'),
      summary: read.text('summary'),
      tags: read.tags('tags'),
      colours: read.choices('colours', ColourWord.values),
      extras: read.extras,
    );

/// The orientation of `view` and, for a top view, `heading`. A view it can't use (an unknown
/// word, a top view without a whole-number heading) and a heading that says something it
/// doesn't use (not 0 on another view, or not the heading kept) are kept as written.
FigureOrientation? _orientation(FieldReader read) {
  final view = read.text('view');
  final heading = read.source['heading'];
  read.integer('heading');
  final orientation = switch (view) {
    'side_left' => FigureOrientation.sideLeft,
    'side_right' => FigureOrientation.sideRight,
    'front' => FigureOrientation.front,
    'none' => FigureOrientation.none,
    'top' when heading is num && heading.isFinite =>
      FigureOrientation.top(heading.round()),
    _ => null,
  };
  if (orientation == null && view != unknownChoice) read.keep('view');
  final used = orientation?.headingDeg;
  if (heading != null && heading != 0 && heading != used) read.keep('heading');
  return orientation;
}
