// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory;

import '../../../library/library.dart';
import '../../domain/sent_texts.dart';
import 'answer_reading.dart';

/// The AI scan's request (ADR-0017): one straightened drawing in, per figure a rough box and
/// what it is, per drawing a title, a description and tags.

/// The scan format's version, stored with each result (plan 3); sent nowhere. 2: tags in English,
/// fixed word lists for form, style, mood, character, pose and technique (owner, 2026-12-16).
/// 3 (plan glow-tags): per figure the `light` and `glow` words, and every drawn sun, moon and
/// star asked for as a figure of its own with the role `fixed`.
const scanFormatVersion = 3;

/// The schema's name for the provider.
const scanSchemaName = 'drawing_analysis';

/// The answer's token cap: room for a reasoning model's thinking (the first run, 2026-12-15:
/// Qwen 3.8 Flash used about 2,000 reasoning tokens before about 1,500 of answer, and 3000 cut 4
/// answers of 6) plus a long answer. A cut answer (`finish_reason: length`) is invalid output.
const scanMaxOutputTokens = 12000;

/// The drawing is sent with at most this long side, in pixels.
const scanMaxLongSide = 1280;

/// The language a model writes its text in, by app language.
const languageNames = {'de': 'German', 'en': 'English'};

/// The request for one drawing: [jpeg] is the prepared image (long side ≤ [scanMaxLongSide]),
/// [language] the app's language ('de' or 'en'); the family's [hint] (plan one-tap-story,
/// Decision 4) goes as a text part after the image ([scanHintText]).
AiRequest scanRequest(Uint8List jpeg, String language, {String? hint}) =>
    AiRequest(
      slot: AiModelSlot.vision,
      instructions: scanInstructions(language),
      parts: [
        AiImage(jpeg, 'image/jpeg'),
        if (scanHintText(hint) case final text?) AiText(text),
      ],
      outgoingText: [
        if (hint != null && hint.trim().isNotEmpty)
          AiTextPart(hint.trim(), const AiTextOrigin(ScanTextKind.hint)),
      ],
      schemaName: scanSchemaName,
      jsonSchema: scanSchema,
      maxOutputTokens: scanMaxOutputTokens,
      fieldLimits: scanFieldLimits,
    );

/// The text part that carries the family's [hint] (null: none, or blank). The family's words are
/// quoted as they typed them; the instructions say how to use them.
String? scanHintText(String? hint) {
  final text = hint?.trim() ?? '';
  if (text.isEmpty) return null;
  return 'The family wrote this about the drawing (it may name figures and say who they are):\n'
      '"""\n$text\n"""';
}

/// The longest texts stored per answer field (architecture review A3): a figure's name, and the
/// stage set title and setting a stage set takes over (`AnalysisLimits.maxTextLength`, which
/// every store of them holds). The other texts (descriptions, tag words) have no stored limit:
/// the gateway's default applies. The instructions ask for far less.
const scanFieldLimits = {
  'name': FigureLimits.maxNameLength,
  'stageSetTitle': AnalysisLimits.maxTextLength,
  'setting': AnalysisLimits.maxTextLength,
};

/// The instructions for [language] (in English, like all model instructions; the gateway puts
/// its kid-safe preamble before them). The limits the answer is asked to keep are here, not in
/// the schema: not every provider accepts length or count limits in a schema (ADR-0017).
String scanInstructions(String language) {
  final name = languageNames[language] ??
      (throw ArgumentError.value(language, 'language', 'must be de or en'));
  return '''
The image is a photo of a child's drawing: the paper, straightened. List what is drawn on it, so that the app can cut the figures out and use them in a paper puppet theater.

FIGURES: every separate thing a family would want as a figure of its own: characters (people, animals, creatures), things that could be held or moved (a ball, a cake), and scenery (a house, a tree, the sun, a cloud). Not: the ground, the sky, scribbled or painted background areas, frames, writing or tiny marks. At most ${AnalysisLimits.askedFigures}, the most important first.

For each figure:
${figureFieldLines()}

DRAWING, as a whole:
- title: a short title for the drawing, at most ${AnalysisLimits.askedTitleLength} characters.
- summary: two or three short sentences about what the drawing shows, at most ${AnalysisLimits.askedSummaryLength} characters.
- tags, as for the figures: from the list: style (how it looks beyond being a child's drawing; an empty list if nothing stands out), mood (the feeling it gives), technique (what it was made with); in your own words: theme (what it is about: family, animals, friendship, …), setting (where it takes place: meadow, bedroom, zoo, …).
- stageSetTitle: a short title for a puppet theater scene made from this drawing, at most ${AnalysisLimits.askedTitleLength} characters.
- setting: where a story with this drawing would take place, in a few words, at most ${AnalysisLimits.askedSettingLength} characters ("a meadow under a rainbow").

$scanLightsParagraph

THE FAMILY'S WORDS: a text after the image may say what the family wrote about the drawing. When it clearly gives a name to a figure that is drawn (by what it is, its colour or where it is), use that name for it; when it says what a drawn figure is or does in the story (a hero, a friend who talks, a house where they live), use that for its role. Never add a figure that is not drawn, and ignore what does not fit the drawing.

Write every name, what, title, summary and setting in $name, with its own letters (in German ä, ö, ü and ß, not ae, oe or ue); every tag word in English, once. Describe only what is drawn; when unsure about a text, answer "" (or an empty list).''';
}

/// What the scan asks about lights (plan glow-tags, Decision 4), next to the family's words:
/// the sky bodies as figures of their own with the role `fixed` (so the theater can hide them by
/// day or night), and every light marked with its words.
const scanLightsParagraph =
    '''LIGHTS: every drawn sun, moon and star is a figure of its own, even a small one (a group of small stars may be one figure), with the role "fixed". Give every figure that gives light or could glow its light and glow words (see the tags), also when the family's words don't mention it.''';

/// The fields of one figure as the scan's instructions list them, one line each; without [box]
/// and [colours] for the per-figure assessment (plan ask-the-ai-again: one figure, cut out, its
/// colours measured on the device).
String figureFieldLines({bool box = true, bool colours = true}) => [
      for (final MapEntry(:key, :value) in _figureFieldLines.entries)
        if ((box || key != 'box') && (colours || key != 'colours')) value,
    ].join('\n');

/// The scan's figure fields' instruction lines, by field, in the answer's order.
final Map<String, String> _figureFieldLines = {
  'what':
      '''- what: what it is, in a few words, at most ${AnalysisLimits.askedWhatLength} characters ("rabbit", "princess with a crown").''',
  'box':
      '''- box: [x0, y0, x1, y1], exactly four numbers: the smallest box around the whole figure (hair, ears, tail, feet and anything it holds included), as fractions of the image's width and height measured from its top left corner: x0 left edge, y0 top edge, x1 right edge, y1 bottom edge, each from 0 to 1, with x0 < x1 and y0 < y1. Not pixels, not 0 to 1000, not y first.''',
  'name':
      '''- name: a short, friendly name a child might give it, at most ${AnalysisLimits.askedNameLength} characters ("Hoppel", "the big tree"); "" if none fits.''',
  'role':
      '''- role: "actor" for a character that could speak and act in a story, "movable" for a thing that is moved in a story, "fixed" for scenery that stays in its place; "unknown" if you can't tell.''',
  'makesSounds':
      '''- makesSounds: true if it makes a noise of its own (a barking dog, a ringing clock, a honking car), otherwise false. Whether it could talk is the role's question, not this one's.''',
  'view':
      '''- view: how it is drawn: "side_left" (from the side, facing left), "side_right" (from the side, facing right), "front", "top" (from above, like a boat or a car seen from above), "none" (no direction, like a ball or the sun); "unknown" if you can't tell.''',
  'heading':
      '''- heading: only for view "top": the direction it points in, in whole degrees counter-clockwise, 0 = right, 90 = up; 0 for every other view.''',
  'sizeClass':
      '''- sizeClass: how big it is in its own world, not on the paper: "tiny" (a ladybird, a ring), "small" (a mouse, a cup), "medium" (a child, a dog, a chair), "large" (a horse, a car, a tree), "huge" (a house, a mountain, the sun); "unknown" if you can't tell.''',
  'colours':
      '''- colours: up to ${AnalysisLimits.askedColours} main colours, from the list.''',
  'summary':
      '''- summary: one or two short sentences about how it looks, at most ${AnalysisLimits.askedSummaryLength} characters.''',
  'tags':
      '''- tags, in English (whatever the language of the texts), up to ${AnalysisLimits.askedWordsPerCategory} per category, an empty list where nothing fits: from the list: form (its outline shape only, not its pose or how it is drawn), mood (the feeling it shows or gives), character (its personality, for characters only; an empty list for things), pose (what its body does; not the view); in your own words, lowercase and singular, one or two words each, at most ${AnalysisLimits.askedTagWordLength} characters: kind (what it is, from general to specific: "animal", "cat"; "person", "princess"; "plant", "tree"; also vehicle, building, food, toy, furniture, …); from the list, for a figure that gives light or could glow (an empty list for everything else, which is most figures): light (what kind of light it is: "sun", "moon", "star", "lamp" (any lamp, lantern or torch), "candle", "fire" (a campfire, a fireplace, a flame), "window" (can glow at night), "rainbow", "magic" (something that is obviously magical: a wand, a crystal, a glowing potion, fairy dust), "other_light" (anything else that gives light: a glowing screen, a lighthouse)), glow (how it glows: "optional" when it could glow but needn't, like a window, a TV, a lantern that may be off or a magic thing at rest, and one colour that fits it: "warm", "golden", "white", "silver", "blue", "green", "pink", "purple", "red", or "changing" for changing colours).''',
};

/// A text field: no length limit in the schema (Anthropic rejects `maxLength`, Gemini ignores
/// it); the limit asked for is in the instructions, and "" means unknown.
const Map<String, Object?> _text = PortableSchema.text;

/// A choice of [values] or [unknownChoice] (no null: providers differ on null in `enum`).
Map<String, Object?> _choice(Iterable<String> values) =>
    PortableSchema.choice(values, orUnknown: true);

/// A box or a point: a list of numbers (no `minItems`/`maxItems`: Anthropic accepts only
/// `minItems` 0 or 1; the count is asked for in the instructions and checked by the parser).
const Map<String, Object?> numberList = PortableSchema.numbers;

/// The tags of [categories]: a fixed list's words as an enum, open words as text, each under
/// its wire key ([scanTagKey]) with the words the scan asks ([scanTagWords]).
Map<String, Object?> tagsSchema(List<TagCategory> categories) =>
    PortableSchema.object({
      for (final category in categories)
        scanTagKey(category):
            PortableSchema.list(switch (scanTagWords(category)) {
          final words? => PortableSchema.choice(words),
          null => _text,
        }),
    });

/// The key the scan's request and answer use for [category] (plan effects-round-2, Q2: the
/// scan keeps `light` for [TagCategory.lightsource] until its wording is measured again; the
/// answer's `light` reads back as [TagCategory.lightsource] through [TagCategory.byId]).
String scanTagKey(TagCategory category) => category == TagCategory.lightsource
    ? TagCategory.oldLightId
    : category.name;

/// The glow words the scan asks (format 3, plan glow-tags); the words plan effects-round-2
/// added (yellow, orange, colourful, cold) are the family's and the writer's until the scan's
/// wording is measured again (Q2).
const scanGlowWords = [
  'optional', 'warm', 'golden', 'white', 'silver', 'blue', 'green', 'pink', //
  'purple', 'red', 'changing',
];

/// The fixed words the scan asks for [category]; null for an open category.
List<String>? scanTagWords(TagCategory category) =>
    category == TagCategory.glow ? scanGlowWords : category.fixedWords;

/// The figure views the scan offers, as the answer names them.
const scanViews = ['side_left', 'side_right', 'front', 'top', 'none'];

/// The fields of one figure in the scan's answer, in order; the per-figure assessment (plan
/// ask-the-ai-again) asks the same fields without `box` and `colours`.
final Map<String, Map<String, Object?>> scanFigureProperties = {
  'what': _text,
  'box': numberList,
  'name': _text,
  'role': _choice(DefaultRole.values.map((r) => r.name)),
  'makesSounds': PortableSchema.boolean,
  'view': _choice(scanViews),
  'heading': PortableSchema.integer,
  'sizeClass': _choice(SizeClass.values.map((s) => s.name)),
  'colours': PortableSchema.list(PortableSchema.choice(
      [for (final colour in ColourWord.values) colour.name])),
  'summary': _text,
  'tags': tagsSchema(TagCategory.figureCategories),
};

/// The strict JSON schema of the answer, in the subset every candidate provider accepts
/// (ADR-0017; OpenRouter passes it on as it is): every object closed and every field required,
/// no union types, no null, no length or count limits (they are in the instructions; the parser
/// keeps whatever comes, owner 2026-12-15).
final Map<String, Object?> scanSchema = PortableSchema.object({
  'figures': PortableSchema.list(PortableSchema.object(scanFigureProperties)),
  'drawing': PortableSchema.object({
    'title': _text,
    'summary': _text,
    'tags': tagsSchema(TagCategory.drawingCategories),
    'stageSetTitle': _text,
    'setting': _text,
  }),
});
