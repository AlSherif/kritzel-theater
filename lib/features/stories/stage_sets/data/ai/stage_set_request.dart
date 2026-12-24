// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

import '../../domain/stage_set.dart';
import '../../domain/stage_set_analysis.dart';

/// The stage set analysis's request and answer (plan stage-set-drafts, Decision 4): one contact
/// sheet of the scenes and the figures as text in; a description, tags, a title and a setting
/// out. The schema keeps to the subset every provider accepts (ADR-0017, checked by the gateway):
/// no length or count limits (asked for in the instructions), no null, closed objects, every
/// field required.

/// The schema's name for the provider.
const stageSetSchemaName = 'stage_set_analysis';

/// The answer's token cap (as the scan: room for a reasoning model's thinking).
const stageSetMaxOutputTokens = 12000;

/// The text part stays under this many characters (the gateway allows 22,000 with the
/// instructions): figure descriptions are left out first, then the last figures.
const stageSetMaxText = 16000;

/// Lengths asked for (the answer is kept whole whatever comes, owner 2026-12-15).
const askedSummaryLength = 300;
const askedTitleLength = 60;
const askedSettingLength = 150;
const askedWordsPerCategory = 6;
const askedTagWordLength = 30;

/// The language a model writes its texts in, by app language.
const _languageNames = {'de': 'German', 'en': 'English'};

/// The categories asked for, by their ids ([stageSetTagCategories]).
final List<TagCategory> _categories = [
  for (final id in stageSetTagCategories) TagCategory.byId(id)!,
];

/// The request for [input] with [sheet] (the prepared contact sheet, a JPEG).
AiRequest stageSetRequest(StageSetAnalysisInput input, Uint8List sheet) =>
    AiRequest(
      slot: AiModelSlot.vision,
      instructions: stageSetInstructions(input.language),
      parts: [
        AiImage(sheet, 'image/jpeg'),
        AiText(stageSetText(input)),
      ],
      outgoingText: [
        for (final (i, f) in input.figures.indexed)
          for (final text
              in [f.name, f.what, f.summary, ...f.tags.prefixed].nonNulls)
            if (text.trim().isNotEmpty)
              AiTextPart(text, AiTextOrigin(StageSetTextKind.figureName, '$i')),
      ],
      schemaName: stageSetSchemaName,
      jsonSchema: stageSetSchema,
      maxOutputTokens: stageSetMaxOutputTokens,
      fieldLimits: stageSetFieldLimits,
    );

/// The longest texts stored per answer field (architecture review A3): the stage set's title
/// and setting. The description's summary and tag words have no stored limit: the gateway's
/// default applies. The instructions ask for far less.
const stageSetFieldLimits = {
  'title': StageSetLimits.maxNameLength,
  'setting': StageSetLimits.maxSettingLength,
};

/// The instructions (English, like all model instructions; the gateway puts its kid-safe
/// preamble before them).
String stageSetInstructions(String language) {
  final name = _languageNames[language] ??
      (throw ArgumentError.value(language, 'language', 'must be de or en'));
  return '''
The image shows the scenes of a stage set for a paper puppet theater that a family built from children's drawings: each scene is numbered in its top left corner (1 first, row by row). The text names the figures placed in each scene and how the scenes follow each other. Describe the stage set as a whole, so that the family can find it again and a story can be written for it later.

Answer:
- summary: two or three short sentences about what the stage set shows and what could happen there, at most $askedSummaryLength characters. A description, not a story.
- tags, in English (whatever the language of the texts), up to $askedWordsPerCategory per category, an empty list where nothing fits: from the list: style (how it looks beyond being made of children's drawings; an empty list if nothing stands out), mood (the feeling it gives), technique (what the drawings were made with); in your own words, lowercase and singular, one or two words each, at most $askedTagWordLength characters: theme (what it is about: family, animals, friendship, …), setting (where it takes place: meadow, bedroom, zoo, …).
- title: a short title for the stage set, at most $askedTitleLength characters.
- setting: where a story in this stage set would take place, in a few words, at most $askedSettingLength characters ("a meadow under a rainbow").

Write the summary, title and setting in $name, with its own letters (in German ä, ö, ü and ß, not ae, oe or ue); every tag word in English, once. Describe only what is there; when unsure about a text, answer "" (or an empty list).''';
}

/// The text part: the scene count, the ways between the scenes and every placed figure with its
/// name, stage role and description words. Under [stageSetMaxText] characters: descriptions
/// are left out first, then the last figures (with a count of those left out).
String stageSetText(StageSetAnalysisInput input) {
  String build({required bool summaries, int? figures}) {
    final out = StringBuffer()..writeln('Scenes: ${input.scenes.length}.');
    for (final (i, way) in input.ways.indexed) {
      out.writeln('From scene ${i + 1} the way goes ${way.name} '
          'to scene ${i + 2}.');
    }
    final shown = figures == null ? input.figures : input.figures.take(figures);
    if (input.figures.isEmpty) out.writeln('No figures are placed.');
    for (final f in shown) {
      out.write('- Scene ${f.scene + 1}: ');
      out.write(f.name == null ? 'a figure without a name' : '"${f.name}"');
      out.write(' (${_roleText(f.role)})');
      if (f.what case final what?) out.write(', $what');
      if (!f.tags.isEmpty) out.write('; tags: ${f.tags.prefixed.join(', ')}');
      if (summaries && f.summary != null) out.write('; ${f.summary}');
      out.writeln('.');
    }
    final left = input.figures.length - shown.length;
    if (left > 0) out.writeln('… and $left more figures.');
    return out.toString();
  }

  final full = build(summaries: true);
  if (full.length <= stageSetMaxText) return full;
  final short = build(summaries: false);
  if (short.length <= stageSetMaxText) return short;
  var count = input.figures.length;
  var text = short;
  while (count > 0 && text.length > stageSetMaxText) {
    count = count * 3 ~/ 4;
    text = build(summaries: false, figures: count);
  }
  return text;
}

String _roleText(StageRole role) => switch (role) {
      StageRole.actor => 'an actor',
      StageRole.movable => 'a prop that can be moved',
      StageRole.fixed => 'scenery',
    };

/// The strict JSON schema of the answer (ADR-0017's portable subset, built with `ai_access`'s
/// [PortableSchema]; the tags as the scan's).
final Map<String, Object?> stageSetSchema = PortableSchema.object({
  'summary': PortableSchema.text,
  'tags': PortableSchema.object({
    for (final category in _categories)
      category.name: PortableSchema.list(switch (category.fixedWords) {
        final words? => PortableSchema.choice(words),
        null => PortableSchema.text,
      }),
  }),
  'title': PortableSchema.text,
  'setting': PortableSchema.text,
});

/// The analysis in [json] (the gateway's parsed answer), kept whole (owner, 2026-12-15), read
/// with `ai_access`'s [AnswerReader] as the scan reads its answers (architecture review A5):
/// texts trimmed (empty → null); tags by [TagSet.fromAnswer] (a word of a fixed list written
/// loosely mapped to its id, words outside the lists kept as written, tags of an unknown category
/// kept under its id, a single word read as a one-word list); whatever can't be mapped (a value
/// of the wrong type, an object or a list among the words, a field the format doesn't have) in
/// the extras as written.
StageSetAnalysis parseStageSetAnswer(Map<String, Object?> json,
    {required String model, double? costUsd, required String language}) {
  final read = AnswerReader(json);
  final summary = read.text('summary');
  final tags = TagSet.fromAnswer(read.wordLists('tags'));
  return StageSetAnalysis(
    summary: summary,
    tags: tags,
    title: read.text('title'),
    setting: read.text('setting'),
    extras: read.extras,
    model: model,
    costUsd: costUsd,
    language: language,
  );
}
