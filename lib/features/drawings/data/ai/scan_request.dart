// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../domain/drawing_analysis.dart';
import '../../domain/figure.dart';
import '../../domain/metadata.dart';

/// The AI scan's request (ADR-0017): one straightened drawing in, per figure a rough box and
/// what it is, per drawing a title, a description and tags.

/// The scan format's version, stored with each result (plan 3); sent nowhere.
const scanFormatVersion = 1;

/// The schema's name for the provider.
const scanSchemaName = 'drawing_analysis';

/// The answer's token cap.
const scanMaxOutputTokens = 3000;

/// The drawing is sent with at most this long side, in pixels.
const scanMaxLongSide = 1280;

/// The language a model writes its text in, by app language.
const languageNames = {'de': 'German', 'en': 'English'};

/// The request for one drawing: [jpeg] is the prepared image (long side ≤ [scanMaxLongSide]),
/// [language] the app's language ('de' or 'en').
AiRequest scanRequest(Uint8List jpeg, String language) => AiRequest(
      slot: AiModelSlot.vision,
      instructions: scanInstructions(language),
      parts: [AiImage(jpeg, 'image/jpeg')],
      schemaName: scanSchemaName,
      jsonSchema: scanSchema,
      maxOutputTokens: scanMaxOutputTokens,
    );

/// The instructions for [language] (in English, like all model instructions; the gateway puts
/// its kid-safe preamble before them).
String scanInstructions(String language) {
  final name = languageNames[language] ??
      (throw ArgumentError.value(language, 'language', 'must be de or en'));
  return '''
The image is a photo of a child's drawing: the paper, straightened. List what is drawn on it, so that the app can cut the figures out and use them in a paper puppet theater.

FIGURES: every separate thing a family would want as a figure of its own: characters (people, animals, creatures), things that could be held or moved (a ball, a cake), and scenery (a house, a tree, the sun, a cloud). Not: the ground, the sky, scribbled or painted background areas, frames, writing or tiny marks. At most ${AnalysisLimits.askedFigures}, the most important first.

For each figure:
- what: what it is, in a few words ("rabbit", "princess with a crown").
- box: [x0, y0, x1, y1], the smallest box around the whole figure (hair, ears, tail, feet and anything it holds included), as fractions of the image's width and height measured from its top left corner: x0 left edge, y0 top edge, x1 right edge, y1 bottom edge, each from 0 to 1, with x0 < x1 and y0 < y1. Not pixels, not 0 to 1000, not y first.
- name: a short, friendly name a child might give it ("Hoppel", "the big tree"); null if none fits.
- role: "actor" for a character that could speak and act in a story, "movable" for a thing that is moved in a story, "fixed" for scenery that stays in its place.
- makesSounds: true if it would make sounds in a story (a barking dog, a ringing clock), otherwise false.
- view: how it is drawn: "side_left" (from the side, facing left), "side_right" (from the side, facing right), "front", "top" (from above, like a boat or a car seen from above), "none" (no direction, like a ball or the sun).
- heading: only for view "top": the direction it points in, in degrees counter-clockwise, 0 = right, 90 = up; otherwise null.
- sizeClass: how big it is in its own world, not on the paper: "tiny" (a ladybird, a ring), "small" (a mouse, a cup), "medium" (a child, a dog, a chair), "large" (a horse, a car, a tree), "huge" (a house, a mountain, the sun).
- colours: up to ${AnalysisLimits.askedColours} main colours, from the list.
- summary: one or two short sentences about how it looks.
- tags: short words (one or two words each, up to ${AnalysisLimits.askedWordsPerCategory} per category, an empty list where nothing fits): kind (what kind of thing: animal, person, plant, vehicle, building, food, toy, …), form (its shape), style (how it is drawn or how it looks), mood (the feeling it gives), character (its personality; characters only), pose (how it stands or moves).

DRAWING, as a whole:
- title: a short title for the drawing.
- summary: two or three short sentences about what the drawing shows.
- tags: theme (what it is about), setting (where it takes place), style, mood, technique (pencil, paint, felt pen, crayon, …).
- stageSetTitle: a short title for a puppet theater scene made from this drawing.
- setting: where a story with this drawing would take place, in a few words ("a meadow under a rainbow").

Write every name, what, title, summary, setting and tag word in $name. Describe only what is drawn; when unsure, leave a field out (null or an empty list).''';
}

Map<String, Object?> _text(int maxLength) => {
      'type': ['string', 'null'],
      'maxLength': maxLength,
    };

Map<String, Object?> _choice(Iterable<String> values) => {
      'type': ['string', 'null'],
      'enum': [...values, null],
    };

/// A box or a point: [count] numbers.
Map<String, Object?> numberList(int count) => {
      'type': 'array',
      'items': {'type': 'number'},
      'minItems': count,
      'maxItems': count,
    };

Map<String, Object?> _tags(List<TagCategory> categories) => {
      'type': 'object',
      'properties': {
        for (final category in categories)
          category.name: {
            'type': 'array',
            'items': {
              'type': 'string',
              'maxLength': AnalysisLimits.askedTagWordLength,
            },
            'maxItems': AnalysisLimits.askedWordsPerCategory,
          },
      },
      'required': [for (final category in categories) category.name],
      'additionalProperties': false,
    };

Map<String, Object?> _object(Map<String, Map<String, Object?>> properties) => {
      'type': 'object',
      'properties': properties,
      'required': properties.keys.toList(),
      'additionalProperties': false,
    };

/// The figure views the scan offers, as the answer names them.
const scanViews = ['side_left', 'side_right', 'front', 'top', 'none'];

/// The strict JSON schema of the answer: every string has a `maxLength` (all below the
/// gateway's 500 characters; what the model is asked for, the parser keeps longer texts), every field is required and may be null where it can be unknown.
final Map<String, Object?> scanSchema = _object({
  'figures': {
    'type': 'array',
    'maxItems': AnalysisLimits.askedFigures,
    'items': _object({
      'what': _text(AnalysisLimits.askedWhatLength),
      'box': numberList(4),
      'name': _text(AnalysisLimits.askedNameLength),
      'role': _choice(DefaultRole.values.map((r) => r.name)),
      'makesSounds': {
        'type': ['boolean', 'null']
      },
      'view': _choice(scanViews),
      'heading': {
        'type': ['integer', 'null']
      },
      'sizeClass': _choice(SizeClass.values.map((s) => s.name)),
      'colours': {
        'type': 'array',
        'items': {
          'type': 'string',
          'enum': [for (final colour in ColourWord.values) colour.name],
        },
        'maxItems': AnalysisLimits.askedColours,
      },
      'summary': _text(AnalysisLimits.askedSummaryLength),
      'tags': _tags(TagCategory.figureCategories),
    }),
  },
  'drawing': _object({
    'title': _text(AnalysisLimits.askedTitleLength),
    'summary': _text(AnalysisLimits.askedSummaryLength),
    'tags': _tags(TagCategory.drawingCategories),
    'stageSetTitle': _text(AnalysisLimits.askedTitleLength),
    'setting': _text(AnalysisLimits.askedSettingLength),
  }),
});
