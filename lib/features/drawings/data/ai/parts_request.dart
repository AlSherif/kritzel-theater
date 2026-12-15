// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../domain/drawing_analysis.dart';
import 'scan_request.dart';

/// The parts request (ADR-0017): one figure, cut out and laid on white, in; its parts that could
/// move on their own or be taken off or swapped out, each with a box, the point where it is
/// attached, what it is attached to and how. Groundwork for animating a part inside its figure
/// and for cutting it out as a figure of its own (plan 7, M6 parts spike).

/// The parts format's version, stored with each result (plan 7); sent nowhere.
const partsFormatVersion = 1;

/// The schema's name for the provider.
const partsSchemaName = 'figure_parts';

/// The answer's token cap.
const partsMaxOutputTokens = 1000;

/// The figure is sent with at most this long side, in pixels.
const partsMaxLongSide = 768;

/// The request for one figure: [jpeg] is the prepared image (on white, long side ≤
/// [partsMaxLongSide]), [language] the app's language; [name] and [what] are sent as text when
/// known.
AiRequest partsRequest(Uint8List jpeg, String language,
    {String? name, String? what}) {
  final known = partsFigureText(name: name, what: what);
  return AiRequest(
    slot: AiModelSlot.vision,
    instructions: partsInstructions(language),
    parts: [AiImage(jpeg, 'image/jpeg'), if (known != null) AiText(known)],
    schemaName: partsSchemaName,
    jsonSchema: partsSchema,
    maxOutputTokens: partsMaxOutputTokens,
  );
}

/// The text part naming the figure; null when neither [name] nor [what] is known.
String? partsFigureText({String? name, String? what}) {
  String? trimmed(String? text) =>
      text == null || text.trim().isEmpty ? null : text.trim();
  final n = trimmed(name), w = trimmed(what);
  return switch ((n, w)) {
    (null, null) => null,
    (final n?, null) => 'The figure is called "$n".',
    (null, final w?) => 'The figure is: $w.',
    (final n?, final w?) => 'The figure is called "$n". It is: $w.',
  };
}

/// The instructions for [language] (in English; the gateway adds its kid-safe preamble).
String partsInstructions(String language) {
  final name = languageNames[language] ??
      (throw ArgumentError.value(language, 'language', 'must be de or en'));
  return '''
The image shows one figure from a child's drawing, cut out and laid on white. List its parts that could move on their own or be taken off or swapped: limbs, head, tail, wings, ears, and things it holds or wears (a crown, a wand, a hat). Not: the body itself (the rest, which the parts are attached to), eyes, mouth, buttons or patterns. At most ${AnalysisLimits.askedParts}, the biggest first. A figure without such parts (a ball, a house) gets an empty list.

For each part:
- label: a short name ("left arm", "tail", "crown").
- summary: a short description of how it looks.
- box: [x0, y0, x1, y1], the smallest box around the part, as fractions of this image's width and height measured from its top left corner: x0 left edge, y0 top edge, x1 right edge, y1 bottom edge, each from 0 to 1, with x0 < x1 and y0 < y1. Not pixels, not 0 to 1000, not y first.
- attach: [x, y], the point where the part joins what it is attached to, as fractions like the box; null if unclear.
- attachedTo: the position (counting from 0) in your list of the part it is attached to, such as a hand to its arm; null when it is attached to the body.
- link: "joint" (it moves around a joint: an arm, a leg, the head, a tail, a wing), "held" (held in a hand or paw), "worn" (worn: a hat, a crown, a scarf), "fixed" (firmly attached: a wheel, a chimney).

Write every label and summary in $name. Describe only what is drawn.''';
}

/// The strict JSON schema of the answer (every string with a `maxLength` below the gateway's
/// 500 characters).
final Map<String, Object?> partsSchema = {
  'type': 'object',
  'properties': {
    'parts': {
      'type': 'array',
      'maxItems': AnalysisLimits.askedParts,
      'items': {
        'type': 'object',
        'properties': {
          'label': {
            'type': 'string',
            'maxLength': AnalysisLimits.askedPartLabelLength,
          },
          'summary': {
            'type': ['string', 'null'],
            'maxLength': AnalysisLimits.askedPartSummaryLength,
          },
          'box': numberList(4),
          'attach': {
            'type': ['array', 'null'],
            'items': {'type': 'number'},
            'minItems': 2,
            'maxItems': 2,
          },
          'attachedTo': {
            'type': ['integer', 'null']
          },
          'link': {
            'type': ['string', 'null'],
            'enum': [...PartLink.values.map((l) => l.name), null],
          },
        },
        'required': ['label', 'summary', 'box', 'attach', 'attachedTo', 'link'],
        'additionalProperties': false,
      },
    },
  },
  'required': ['parts'],
  'additionalProperties': false,
};
