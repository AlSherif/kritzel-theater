// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../../library/library.dart';
import 'answer_reading.dart';
import 'scan_request.dart';

/// The parts request (ADR-0017): one figure, cut out and laid on white, in; its parts that could
/// move on their own or be taken off or swapped out, each with a box, the point where it is
/// attached, what it is attached to and how. Groundwork for animating a part inside its figure
/// and for cutting it out as a figure of its own (plan 7, M6 parts spike).

/// The parts format's version, stored with each result (plan 7); sent nowhere.
const partsFormatVersion = 1;

/// The schema's name for the provider.
const partsSchemaName = 'figure_parts';

/// The answer's token cap: room for a reasoning model's thinking plus the answer (see
/// [scanMaxOutputTokens]; the probe of 2026-12-15: Muse Ember spent about 7,000 reasoning
/// tokens on one figure and 6000 cut it). A cut answer (`finish_reason: length`) is invalid output.
const partsMaxOutputTokens = 12000;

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
    // No field limits: the parts' labels and descriptions are stored whole, so the gateway's
    // default applies (architecture review A3).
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
- label: a short name, at most ${AnalysisLimits.askedPartLabelLength} characters ("left arm", "tail", "crown").
- summary: a short description of how it looks, at most ${AnalysisLimits.askedPartSummaryLength} characters; "" if there is nothing to say.
- box: [x0, y0, x1, y1], exactly four numbers: the smallest box around the part, as fractions of this image's width and height measured from its top left corner: x0 left edge, y0 top edge, x1 right edge, y1 bottom edge, each from 0 to 1, with x0 < x1 and y0 < y1. Not pixels, not 0 to 1000, not y first.
- attach: [x, y], two numbers: the point where the part joins what it is attached to, as fractions like the box; [] if unclear.
- attachedTo: the position (counting from 0) in your list of the part it is attached to, such as a hand to its arm; -1 when it is attached to the body.
- link: "joint" (it moves around a joint: an arm, a leg, the head, a tail, a wing), "held" (held in a hand or paw), "worn" (worn: a hat, a crown, a scarf), "fixed" (firmly attached: a wheel, a chimney); "unknown" if you can't tell.

Write every label and summary in $name. Describe only what is drawn.''';
}

/// The strict JSON schema of the answer, in the portable subset of [scanSchema]: no union types,
/// no null, no length or count limits (asked for in the instructions); `attachedTo` -1 is the
/// body, an empty `attach` is unknown.
final Map<String, Object?> partsSchema = {
  'type': 'object',
  'properties': {
    'parts': {
      'type': 'array',
      'items': {
        'type': 'object',
        'properties': {
          'label': const {'type': 'string'},
          'summary': const {'type': 'string'},
          'box': numberList,
          'attach': numberList,
          'attachedTo': const {'type': 'integer'},
          'link': {
            'type': 'string',
            'enum': [...PartLink.values.map((l) => l.name), unknownChoice],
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
