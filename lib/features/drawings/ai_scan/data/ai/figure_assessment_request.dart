// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../../library/library.dart';
import '../../domain/drawing_analyzer.dart';
import 'answer_reading.dart';
import 'parts_request.dart'
    show figureTextParts, partsFigureText, partsMaxLongSide;
import 'scan_request.dart';
import 'scan_response.dart' show readFigureFinding;

/// The per-figure assessment ("Ask the AI again", plan ask-the-ai-again; ADR-0017 as amended):
/// one figure, cut out as the family left it and laid on white, with its current name and what
/// it is as text, in; the scan's figure fields without the box and the colours out (the cut
/// stays local, the colours are measured on the device). The same schema rules and the same
/// reader as the scan's figures, so nothing the answer says is cut or dropped.

/// The assessment format's version, stored with each result; sent nowhere. 2 (plan glow-tags):
/// the figure's `light` and `glow` words, as the scan asks them.
const figureAssessmentFormatVersion = 2;

/// The schema's name for the provider.
const figureAssessmentSchemaName = 'figure_assessment';

/// The answer's token cap: room for a reasoning model's thinking plus one figure's answer, as
/// for the parts request ([partsMaxOutputTokens]). A cut answer (`finish_reason: length`) is
/// invalid output.
const figureAssessmentMaxOutputTokens = 12000;

/// The figure is sent with at most this long side, in pixels (as for its parts).
const figureAssessmentMaxLongSide = partsMaxLongSide;

/// The fields of the scan's figure the assessment doesn't ask for: the box (the figure is the
/// whole image) and the colours (measured on the device).
const _notAsked = {'box', 'colours'};

/// The request for one figure: [jpeg] is the prepared image (on white, long side ≤
/// [figureAssessmentMaxLongSide]), [language] the app's language; [name] and [what] are sent as
/// text when known.
AiRequest figureAssessmentRequest(Uint8List jpeg, String language,
    {String? name, String? what}) {
  final known = partsFigureText(name: name, what: what);
  return AiRequest(
    slot: AiModelSlot.vision,
    instructions: figureAssessmentInstructions(language),
    parts: [AiImage(jpeg, 'image/jpeg'), if (known != null) AiText(known)],
    outgoingText: figureTextParts(name: name, what: what),
    schemaName: figureAssessmentSchemaName,
    jsonSchema: figureAssessmentSchema,
    maxOutputTokens: figureAssessmentMaxOutputTokens,
    // The name goes into the figure's name: the scan's limit (architecture review A3).
    fieldLimits: const {'name': FigureLimits.maxNameLength},
  );
}

/// The instructions for [language] (in English; the gateway adds its kid-safe preamble). The
/// figure's fields are the scan's, word for word ([figureFieldLines]).
String figureAssessmentInstructions(String language) {
  final name = languageNames[language] ??
      (throw ArgumentError.value(language, 'language', 'must be de or en'));
  return '''
The image shows one figure from a child's drawing, cut out and laid on white. The family changed it (its cut, its name or what it is) and asks for a fresh look at it, so that the app can use it in a paper puppet theater.

Describe the figure:
${figureFieldLines(box: false, colours: false)}

THE FIGURE'S NAME: a text after the image may say what the figure is called and what it is. When it gives a name, answer that name as the name, written exactly the same way. When it says what the figure is, use that for what, unless the image clearly shows something else.

Write the name, what and summary in $name, with its own letters (in German ä, ö, ü and ß, not ae, oe or ue); every tag word in English, once. Describe only what is drawn; when unsure about a text, answer "" (or an empty list).''';
}

/// The strict JSON schema of the answer: the scan's figure object ([scanFigureProperties])
/// without the box and the colours, in the same portable subset.
final Map<String, Object?> figureAssessmentSchema = PortableSchema.object({
  for (final MapEntry(:key, :value) in scanFigureProperties.entries)
    if (!_notAsked.contains(key)) key: value,
});

/// Reads an assessment answer ([json], already checked by the gateway) into a
/// [FigureAssessment], by the scan's rules ([readFigureFinding]): texts only trimmed, an
/// unknown choice word, a value of the wrong type and every field the format doesn't have kept
/// in the finding's extras, tags of unknown categories in [TagSet.extra]. A `box` or `colours`
/// the answer gives anyway is kept there too, as written (never applied). Throws
/// [AnalysisInvalidOutput] when the answer has none of the asked fields.
FigureAssessment parseFigureAssessment(
  Map<String, Object?> json, {
  required String model,
  double? costUsd,
  required String language,
}) {
  final asked = (figureAssessmentSchema['properties']! as Map).keys;
  if (!asked.any(json.containsKey)) throw const AnalysisInvalidOutput();
  final read = FieldReader({
    for (final MapEntry(:key, :value) in json.entries)
      if (!_notAsked.contains(key)) key: value,
  }, boxConventionOf(model));
  final found = readFigureFinding(read);
  final finding = FigureFinding(
    name: found.name,
    role: found.role,
    makesSounds: found.makesSounds,
    orientation: found.orientation,
    sizeClass: found.sizeClass,
    what: found.what,
    summary: found.summary,
    tags: found.tags,
    extras: {
      ...found.extras,
      for (final key in _notAsked)
        if (json.containsKey(key)) key: json[key],
    },
  );
  return FigureAssessment(
    formatVersion: figureAssessmentFormatVersion,
    model: model,
    costUsd: costUsd,
    language: language,
    finding: finding,
  );
}
